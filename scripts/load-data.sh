#!/usr/bin/env bash
# Upload Synthea FHIR bundles to the HAPI FHIR server.
#
# Usage:  ./scripts/load-data.sh [path-to-fhir-folder] [fhir-base-url]
# Example: ./scripts/load-data.sh synthea/output/fhir
#
# Order matters: hospitals and practitioners go first, because every
# patient bundle points (references) to them.

set -u

DATA_DIR="${1:-synthea/output/fhir}"
FHIR_URL="${2:-http://localhost:8080/fhir}"

if [ ! -d "$DATA_DIR" ]; then
  echo "Folder not found: $DATA_DIR"
  echo "Pass the folder that contains the Synthea .json bundles."
  exit 1
fi

mkdir -p tmp
ok=0
failed=0

upload() {
  local file="$1"
  local code
  code=$(curl -sS -o tmp/last-response.json -w "%{http_code}" \
    -H 'Accept: application/fhir+json' \
    -H 'Content-Type: application/fhir+json;charset=utf-8' \
    -X POST "$FHIR_URL" \
    --data-binary "@$file")

  if [ "$code" -ge 200 ] && [ "$code" -lt 300 ]; then
    echo "OK   ($code) $(basename "$file")"
    ok=$((ok + 1))
  else
    echo "FAIL ($code) $(basename "$file")"
    cp tmp/last-response.json "tmp/error-$(basename "$file")" 2>/dev/null
    failed=$((failed + 1))
  fi
}

echo "Step A: hospitals (Organization, Location)"
for f in "$DATA_DIR"/hospitalInformation*.json; do
  [ -e "$f" ] && upload "$f"
done

echo "Step B: practitioners (Practitioner, PractitionerRole)"
for f in "$DATA_DIR"/practitionerInformation*.json; do
  [ -e "$f" ] && upload "$f"
done

echo "Step C: patient bundles"
for f in "$DATA_DIR"/*.json; do
  case "$(basename "$f")" in
    hospitalInformation*|practitionerInformation*) continue ;;
  esac
  upload "$f"
done

echo
echo "Done.
