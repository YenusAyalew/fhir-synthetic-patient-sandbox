# Count the main resource types on the FHIR server (Windows PowerShell).
# Usage: .\scripts\verify.ps1

param([string]$FhirUrl = "http://localhost:8080/fhir")

foreach ($type in "Patient","Encounter","Observation","Condition","MedicationRequest","Organization","Practitioner") {
    $r = Invoke-RestMethod -Uri "$FhirUrl/$type`?_summary=count"
    "{0,-18} {1}" -f $type, $r.total
}
