param(
  [int]$Port = 5190,
  [ValidateSet("web-server", "chrome")]
  [string]$Mode = "web-server",
  [switch]$RealData,
  [switch]$Demo
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PreviewScript = Join-Path $PSScriptRoot "flutter-dev.ps1"

if (!(Test-Path $PreviewScript)) {
  throw "Missing preview target: $PreviewScript"
}

Push-Location $RepoRoot
try {
  & $PreviewScript -Port $Port -Mode $Mode -RealData:$RealData -Demo:$Demo
} finally {
  Pop-Location
}
