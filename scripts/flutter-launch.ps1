param(
  [int]$Port = 5190
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$DevScript = Join-Path $PSScriptRoot "flutter-dev.ps1"

if (!(Test-Path $DevScript)) {
  throw "Missing launcher target: $DevScript"
}

Start-Process powershell.exe -WorkingDirectory $RepoRoot -ArgumentList @(
  '-NoExit',
  '-ExecutionPolicy', 'Bypass',
  '-File', $DevScript,
  '-Restart',
  '-Port', $Port
)

Write-Host "Flutter launch window opened for http://localhost:$Port"
