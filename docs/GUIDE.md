# Step-by-Step Guide

[← Back to project overview](../README.md) · [FHIR concepts explained](FHIR-CONCEPTS.md)

This guide walks through the full lab in the browser with GitHub Codespaces and explains what each step does and why.

[![Open in GitHub Codespaces](https://github.com/codespaces/badge.svg)](https://codespaces.new/YenusAyalew/fhir-synthetic-patient-sandbox)

---

## What you will build

```mermaid
flowchart LR
    S[Synthea<br/>generates patients] -->|FHIR R4 JSON bundles| L[Load script]
    L -->|POST transaction bundles| H[HAPI FHIR server<br/>port 8080]
    H -->|stores resources| P[(PostgreSQL)]
    U[You, in the browser] -->|REST queries| H
```

| Part | What it is | Why it is here |
|---|---|---|
| **GitHub Codespaces** | A Linux computer in the cloud, opened in your browser with VS Code | Lets you run Docker and Java without installing anything |
| **HAPI FHIR** | Open-source Java implementation of a FHIR server | Gives you a real FHIR REST API to practise against |
| **PostgreSQL** | Relational database | Stores the FHIR resources |
| **Docker Compose** | Runs several containers together | One command starts the whole stack |
| **Synthea** | Synthetic patient generator | Produces full medical histories (encounters, conditions, labs, medications) as FHIR |

## Repository layout

See the [project overview](../README.md#repository-structure) for the full file list.

---

## What you need

- A free GitHub account. That's all.

**Cost:** free GitHub accounts include 120 Codespaces core hours a month (60 hours on the default 2-core machine) and 15 GB of storage. This lab uses about 1 hour. Stop or delete the codespace when you are done (see the end of this guide).

---

## Step 1: Open the lab in Codespaces

Click the **Open in GitHub Codespaces** button at the top, then **Create codespace**.

Or: on this repository page click the green **Code** button → **Codespaces** tab → **Create codespace on main**.

**What this does:** GitHub starts a small Linux computer in the cloud and opens VS Code in your browser. Because of the file `.devcontainer/devcontainer.json`, the computer comes with **Docker** and **Java 17** ready. The first start takes 2 to 4 minutes.

You will see the files on the left and a **terminal** at the bottom. All commands below are typed in that terminal. If you don't see it, use the menu ☰ → **Terminal** → **New Terminal**.

## Step 2: Understand the configuration files

You don't need to edit anything, but click through these files to see what they do.

**`docker-compose.yml`** describes two services (containers):

- `db`: a PostgreSQL 14 database. A *health check* (`pg_isready`) reports when the database is ready to accept connections.
- `fhir`: the HAPI FHIR server on port `8080`. `depends_on ... service_healthy` makes it wait until the database is actually ready.

**`hapi.application.yaml`** is mounted into the HAPI container and tells it:

- where the database is (`jdbc:postgresql://db:5432/hapi`; `db` is the service name, which Docker turns into a hostname),
- which login to use (`admin` / `admin`, fine for a practice lab, never for production),
- to use HAPI's PostgreSQL dialect, and to switch off full-text search indexing so the server starts faster.

## Step 3: Start the FHIR server

```bash
docker compose up -d
./scripts/wait-for-server.sh
```

**What this does:**

- `docker compose up -d` downloads the HAPI and Postgres images and starts both containers in the background (`-d` = detached).
- `wait-for-server.sh` repeatedly calls `GET /fhir/metadata` until the server answers. That endpoint returns the **CapabilityStatement**, the FHIR resource where a server describes itself (FHIR version, supported resources, search parameters).

When you see `Server is ready. "fhirVersion": "4.0.1"`, the server works.

**Open the server in your browser:** a pop-up says an application is running on port 8080. Click **Open in Browser**. You can also open the **Ports** tab next to the terminal and click the 🌐 icon on port 8080. You will see HAPI's web interface at an address like `https://<your-codespace>-8080.app.github.dev`.

### Try it: create one test patient

```bash
curl -sS -H 'Content-Type: application/fhir+json' -X POST \
  http://localhost:8080/fhir/Patient \
  --data-binary '{"resourceType":"Patient","name":[{"use":"official","family":"Test","given":["Upload"]}],"gender":"female","birthDate":"1980-01-01"}'
```

**What this does:** a FHIR **create** (`POST /Patient`). The server returns the patient with a new `id` and `meta.versionId: "1"`.

## Step 4: Generate 100 synthetic patients

```bash
./scripts/generate-patients.sh 100
```

**What this does** (takes about 5 to 10 minutes the first time):

1. `git clone` downloads Synthea's source code into the folder `synthea/`.
2. `./gradlew build -x test` compiles it with Java. `-x test` skips Synthea's own tests to save time.
3. `./run_synthea` simulates 100 lives, from birth to today, with these options:

| Option | Meaning |
|---|---|
| `-p 100` | Generate 100 living patients (some deceased patients are added too, so you will see a few more files) |
| `exporter.fhir.export=true` | Write the output as FHIR R4 JSON |
| `exporter.fhir.transaction_bundle=true` | Wrap each patient in a **transaction Bundle**, so the server saves all of it in one all-or-nothing request |
| `exporter.fhir.upload=false` | Only write files; we upload them ourselves in the next step |

**Result:** files in `synthea/output/fhir/`:

- `hospitalInformation*.json`: Organizations and Locations (hospitals, clinics)
- `practitionerInformation*.json`: Practitioners (doctors, nurses)
- one file per patient, for example `Ana_Gomez_1a2b....json`, holding that patient's whole record

Open one patient file in the editor to see what a FHIR Bundle looks like.

> The `synthea/` folder is listed in `.gitignore`, so it is never pushed to GitHub.

## Step 5: Load the data into HAPI FHIR

```bash
./scripts/load-data.sh synthea/output/fhir
```

**What this does, in order:**

1. **Hospitals first.** Patient records contain references such as `Organization?identifier=...`. Those can only be resolved if the organization already exists on the server.
2. **Practitioners second**, for the same reason: encounters point to the doctor who saw the patient.
3. **Patients last.** Each file is POSTed to the server base URL (`/fhir`). Because each file is a `transaction` Bundle, HAPI creates the Patient, Encounters, Conditions, Observations, MedicationRequests and more in one go, and links them correctly.

The script prints `OK` or `FAIL` for every file and keeps going after an error. Server replies for failed files are saved in `tmp/error-*.json` so you can read the `OperationOutcome` (FHIR's error message format).

Loading 100 patients takes a few minutes, since each bundle holds thousands of resources.

## Step 6: Verify the import

```bash
./scripts/verify.sh
```

Example output:

```
Patient            106
Encounter          5821
Observation        78314
...
```

**What this does:** runs `GET /{ResourceType}?_summary=count` for each type. `_summary=count` asks the server for the total only, without returning the resources themselves.

## Step 7: Explore your data

Add these paths to your HAPI address from Step 3 (`https://<your-codespace>-8080.app.github.dev`), or use `curl http://localhost:8080/...` in the terminal:

| Question | Path |
|---|---|
| First 5 patients | `/fhir/Patient?_count=5` |
| Female patients born before 1960 | `/fhir/Patient?gender=female&birthdate=lt1960-01-01` |
| Patients with diabetes (SNOMED 44054006) | `/fhir/Condition?code=http://snomed.info/sct\|44054006` |
| Body weight measurements (LOINC 29463-7) | `/fhir/Observation?code=http://loinc.org\|29463-7&_count=10` |
| One patient's complete record | `/fhir/Patient/{id}/$everything` |
| Change history of one patient | `/fhir/Patient/{id}/_history` |

Replace `{id}` with an id from the first query. In a browser address bar, type `|` instead of `\|`.

For more queries you can run with one click, open [`queries/sample-queries.http`](../queries/sample-queries.http) in the Codespace.

---

## Stop or delete your codespace (important for your free hours)

- **Stop:** ☰ menu → **Codespaces: Stop Current Codespace**. Codespaces also stop by themselves after 30 minutes without activity. Your data is kept, and you can restart from github.com/codespaces.
- **Delete:** go to <https://github.com/codespaces>, click **⋯** next to the codespace → **Delete**. This frees the storage. You can always create a fresh one from the repository and redo the lab.

After restarting a stopped codespace, run `docker compose up -d` again.

## Troubleshooting

| Problem | Likely cause and fix |
|---|---|
| `docker: command not found` | The codespace was created before `.devcontainer` existed. Delete it and create a new one. |
| `wait-for-server.sh` times out | Check `docker compose logs fhir`. Often fixed with `docker compose restart fhir`. |
| Port 8080 page asks you to sign in | Normal: forwarded ports are private to your GitHub account. Sign in with GitHub. |
| `Permission denied` running a script | Run `chmod +x scripts/*.sh`. |
| Uploads fail with HTTP 400 / 412 about references | Hospital and practitioner files were not loaded first. Rerun `load-data.sh`. |
| Codespace feels slow or runs out of memory | Generate fewer patients, for example `./scripts/generate-patients.sh 20`. |

## Running on your own computer instead (optional)

Install Docker Desktop, Java 17 and Git, clone this repository and run the same commands. On Windows, use Git Bash for the `.sh` scripts, or the PowerShell versions: `.\scripts\load-data.ps1 -DataDir synthea\output\fhir` and `.\scripts\verify.ps1`.

## Key FHIR concepts practised

- **RESTful API:** create (`POST`), read (`GET`), search, history.
- **Resources and references:** how Patient, Encounter, Observation and Organization point to each other.
- **Transaction Bundles:** atomic, all-or-nothing uploads of many resources.
- **Conditional references:** `Organization?identifier=...` resolved by the server at upload time.
- **Search parameters:** prefixes (`lt`, `ge`), `system|code` token search, `_count`, `_summary`.

See [FHIR concepts explained](FHIR-CONCEPTS.md) for more detail on each.

## Credits

- Exercise based on the *FHIR® Fundamentals* course by [Medblocks](https://medblocks.com).
- Synthetic data: [Synthea](https://github.com/synthetichealth/synthea) by The MITRE Corporation.
- Server: [HAPI FHIR](https://hapifhir.io).

HL7® and FHIR® are the registered trademarks of Health Level Seven International and the use of these trademarks does not constitute an endorsement by HL7.
