param(
  [int]$Port = 5190
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$PreviewScript = Join-Path $PSScriptRoot "flutter-dev.ps1"

if (!(Test-Path $PreviewScript)) {
  throw "Missing preview target: $PreviewScript"
}

Start-Process powershell.exe -WorkingDirectory $RepoRoot -ArgumentList @(
  '-NoExit',
  '-ExecutionPolicy', 'Bypass',
  '-File', $PreviewScript,
  '-Port', $Port
) -WindowStyle Hidden

Write-Host "Flutter preview window opened for http://localhost:$Port"
