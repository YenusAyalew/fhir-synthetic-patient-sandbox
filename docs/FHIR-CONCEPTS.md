# FHIR Concepts Behind This Lab

[← Back to project overview](../README.md) · [Step-by-step guide](GUIDE.md)

This page explains the FHIR ideas you use in each step of the lab, in plain language.

---

## 1. What is FHIR?

**FHIR** (Fast Healthcare Interoperability Resources, pronounced "fire") is a standard from HL7 International for exchanging health data between systems. It combines two things:

- a **data model**: health information is split into small building blocks called *resources*, and
- a **web API**: those resources are created, read, searched and updated over HTTP, just like any modern web service.

This lab uses **FHIR R4** (version 4.0.1), the version most widely used in production today.

## 2. Resources: the building blocks

A resource is one unit of health information with a defined structure. The ones you will meet in the Synthea data:

| Resource | Represents | Example |
|---|---|---|
| `Patient` | A person receiving care | Name, gender, birth date, address |
| `Organization` | A hospital, clinic or payer | "General Hospital" |
| `Location` | A physical place | A clinic building |
| `Practitioner` | A health professional | A doctor or nurse |
| `Encounter` | A contact between patient and provider | A clinic visit on 3 May 2019 |
| `Condition` | A diagnosis or problem | Type 2 diabetes |
| `Observation` | A measurement or finding | Body weight 72 kg, HbA1c 6.8% |
| `MedicationRequest` | A prescription | Metformin 500 mg |
| `Procedure` | Something done to the patient | Appendectomy |
| `Immunization` | A vaccine given | Influenza vaccine |
| `Claim`, `ExplanationOfBenefit` | Billing and insurance | Cost of a visit |

Every resource has a `resourceType` and, once stored, an `id`.

## 3. References: how resources link together

Resources point to each other with **references**. An Observation does not copy the patient's details; it says *which* patient it belongs to:

```json
{
  "resourceType": "Observation",
  "subject":   { "reference": "Patient/123" },
  "encounter": { "reference": "Encounter/456" },
  "code": { "coding": [{ "system": "http://loinc.org", "code": "29463-7", "display": "Body weight" }] },
  "valueQuantity": { "value": 72, "unit": "kg" }
}
```

Together, the references form a graph: Patient → Encounters → Conditions, Observations, Medications → Practitioner and Organization.

## 4. Bundles and transactions

A **Bundle** is a container that holds many resources. Synthea writes each patient as a **transaction Bundle**:

- each entry says what to do (`"request": { "method": "POST", "url": "Patient" }`),
- the whole Bundle is sent in **one** request to the server's base URL (`POST /fhir`),
- the server processes it **atomically**: either everything is saved, or nothing is.

Inside the Bundle, resources point to each other with temporary IDs (`urn:uuid:...`). The server replaces these with real IDs when it saves them, so the links stay correct.

## 5. Conditional references: why load order matters

Patient Bundles refer to hospitals and clinicians by **identifier**, not by server ID, for example:

```
Organization?identifier=https://github.com/synthetichealth/synthea|abc-123
```

This means "the Organization with this identifier, whatever its ID is on this server". The server looks it up at upload time. That only works if the Organization **already exists**, which is why `load-data.sh` uploads `hospitalInformation` and `practitionerInformation` before any patients.

## 6. The REST API

| Action | HTTP | Example |
|---|---|---|
| Create | `POST` | `POST /fhir/Patient` |
| Read | `GET` | `GET /fhir/Patient/123` |
| Update | `PUT` | `PUT /fhir/Patient/123` |
| Delete | `DELETE` | `DELETE /fhir/Patient/123` |
| Search | `GET` with parameters | `GET /fhir/Patient?family=Smith` |
| History | `GET .../_history` | `GET /fhir/Patient/123/_history` |
| Capabilities | `GET /metadata` | What the server supports |

Every change creates a new **version** (`meta.versionId`), so the full history is kept.

## 7. Searching

FHIR search uses URL parameters:

| Feature | Example | Meaning |
|---|---|---|
| Simple match | `gender=female` | Exact value |
| Prefixes | `birthdate=lt1960-01-01` | `lt` less than, `gt` greater than, `ge`, `le`, `eq` |
| Token (code) search | `code=http://loinc.org\|29463-7` | Code `29463-7` in the LOINC system |
| AND | `gender=female&birthdate=lt1960` | Both conditions |
| OR | `code=44054006,73211009` | Either code |
| Paging | `_count=10` | 10 results per page |
| Totals only | `_summary=count` | Just the number of matches |
| Include linked resources | `Observation?_include=Observation:subject` | Also return the Patients |
| Reverse include | `Patient?_revinclude=Condition:subject` | Also return each patient's Conditions |

## 8. Terminologies: speaking the same language

Codes make data comparable across systems. Synthea uses:

- **SNOMED CT**: clinical findings and diagnoses (`44054006` = Diabetes mellitus type 2)
- **LOINC**: lab tests and measurements (`29463-7` = Body weight)
- **RxNorm**: medications
- **CVX**: vaccines

A code is always paired with its **system** (the URL of the terminology), so `29463-7` can never be confused with the same number in another code system.

## 9. CapabilityStatement

`GET /fhir/metadata` returns the server's **CapabilityStatement**: its FHIR version, the resources it supports, and the searches and operations it allows. Client apps read it to find out what a server can do. In this lab, `wait-for-server.sh` uses it to check that the server is up.

---

## Further reading

- [FHIR R4 specification](https://hl7.org/fhir/R4/)
- [FHIR search](https://hl7.org/fhir/R4/search.html)
- [Bundles and transactions](https://hl7.org/fhir/R4/http.html#transaction)
- [Synthea wiki](https://github.com/synthetichealth/synthea/wiki)
- [HAPI FHIR documentation](https://hapifhir.io/hapi-fhir/docs/)
