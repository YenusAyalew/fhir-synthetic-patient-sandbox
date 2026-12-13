#!/usr/bin/env bash
# Wait until the HAPI FHIR server answers, then print its FHIR version.
# Usage: ./scripts/wait-for-server.sh [fhir-base-url]

FHIR_URL="${1:-http://localhost:8080/fhir}"
echo "Waiting for $FHIR_URL ..."
for i in $(seq 1 60); do
  if reply=$(curl -sf "$FHIR_URL/metadata"); then
    version=$(echo "$reply" | grep -o '"fhirVersion" *: *"[^"]*"' | head -1)
    echo "Server is ready. $version"
    exit 0
  fi
  sleep 5
done
echo "Server did not start within 5 minutes. Check: docker compose logs fhir"
exit 1
