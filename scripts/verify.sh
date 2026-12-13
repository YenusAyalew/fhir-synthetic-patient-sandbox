#!/usr/bin/env bash
# Count the main resource types on the FHIR server.
# Usage: ./scripts/verify.sh [fhir-base-url]

FHIR_URL="${1:-http://localhost:8080/fhir}"

for type in Patient Encounter Observation Condition MedicationRequest Organization Practitioner; do
  total=$(curl -s "$FHIR_URL/$type?_summary=count" | grep -o '"total" *: *[0-9]*' | grep -o '[0-9]*$')
  printf "%-18s %s\n" "$type" "${total:-?}"
done
