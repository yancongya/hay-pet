$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
Push-Location $RepoRoot
try {
  Write-Host "Initializing reference submodules..."
  git submodule update --init --recursive reference/BeeCount reference/BeeCount-Cloud reference/honeycomb

  Write-Host "Reference submodules are ready."
  Write-Host ""
  Write-Host "Optional: reference/hay-pet-v1 is not tracked because it is large and currently local-only."
  Write-Host "If you need it on this machine, copy it from the old project archive or create a dedicated hay-pet-v1 repository and clone it into reference/hay-pet-v1."
} finally {
  Pop-Location
}
