# Upload Synthea FHIR bundles to the HAPI FHIR server (Windows PowerShell).
#
# Usage:   .\scripts\load-data.ps1 -DataDir synthea\output\fhir
# If scripts are blocked, run once:  Set-ExecutionPolicy -Scope Process Bypass
#
# Order matters: hospitals and practitioners go first, because every
# patient bundle points (references) to them.

param(
    [string]$DataDir = "synthea\output\fhir",
    [string]$FhirUrl = "http://localhost:8080/fhir"
)

if (-not (Test-Path $DataDir)) {
    Write-Host "Folder not found: $DataDir"
    exit 1
}

New-Item -ItemType Directory -Force -Path tmp | Out-Null
$script:ok = 0
$script:failed = 0

function Send-Bundle($file) {
    try {
        Invoke-RestMethod -Method Post -Uri $FhirUrl `
            -ContentType "application/fhir+json; charset=utf-8" `
            -Headers @{ Accept = "application/fhir+json" } `
            -InFile $file.FullName | Out-Null
        Write-Host "OK   $($file.Name)"
        $script:ok++
    }
    catch {
