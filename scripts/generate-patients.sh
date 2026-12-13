#!/usr/bin/env bash
# Download, build and run Synthea to create synthetic patients as FHIR R4 bundles.
# Usage: ./scripts/generate-patients.sh [number-of-patients]
# Output: synthea/output/fhir/*.json

set -e
COUNT="${1:-100}"

if [ ! -d synthea ]; then
  echo "Downloading Synthea..."
  git clone --depth 1 https://github.com/synthetichealth/synthea.git
fi

cd synthea
echo "Building Synthea (first time takes a few minutes)..."
./gradlew build -x test -q

echo "Generating $COUNT patients..."
./run_synthea -p "$COUNT" \
  --exporter.fhir.export=true \
  --exporter.fhir.transaction_bundle=true \
  --exporter.fhir.upload=false

echo
echo "Done. Files created: $(ls output/fhir/*.json | wc -l) in synthea/output/fhir/"
