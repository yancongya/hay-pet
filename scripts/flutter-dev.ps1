param(
  [int]$Port = 5190,
  [switch]$Restart,
  [switch]$Check
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$FlutterDir = Join-Path $RepoRoot "flutter"
$FlutterBin = "F:\dev\flutter-sdk\flutter\bin"
$LogFile = Join-Path $FlutterDir "flutter-run.log"
$ErrFile = Join-Path $FlutterDir "flutter-run.err.log"

if (!(Test-Path (Join-Path $FlutterBin "flutter.bat"))) {
  throw "Flutter SDK not found at $FlutterBin"
}

$env:Path = "$FlutterBin;$env:Path"

function Get-PortProcessIds {
  param([int]$TargetPort)
  $lines = netstat -ano | Select-String ":$TargetPort\s"
  $ids = @()
  foreach ($line in $lines) {
    if ($line.Line -match "LISTENING\s+(\d+)$") {
      $ids += [int]$Matches[1]
    }
  }
  $ids | Select-Object -Unique
}

if ($Check) {
  $pids = @(Get-PortProcessIds -TargetPort $Port)
  if ($pids.Count -gt 0) {
    Write-Host "Flutter dev server is running on port $Port."
    Write-Host "Stop it first before running checks:"
    Write-Host "  powershell -ExecutionPolicy Bypass -File scripts\flutter-stop.ps1"
    exit 0
  }
  Push-Location $FlutterDir
  try {
    flutter pub get
    flutter analyze
    flutter test
  } finally {
    Pop-Location
  }
  exit 0
}

$pids = @(Get-PortProcessIds -TargetPort $Port)
if ($pids.Count -gt 0) {
  if ($Restart) {
    foreach ($processId in $pids) {
      Stop-Process -Id $processId -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 1
  } else {
    Write-Host "Flutter dev server already appears to be running on port $Port."
    Write-Host "Open: http://localhost:$Port"
    Write-Host "Use -Restart to stop it and launch a fresh session."
    exit 0
  }
}

Remove-Item $LogFile, $ErrFile -Force -ErrorAction SilentlyContinue

Push-Location $FlutterDir
try {
  flutter pub get
  Write-Host "Starting Flutter on Chrome at http://localhost:$Port ..."
  Write-Host "Logs: $LogFile"
  flutter run -d chrome --web-port $Port --web-hostname localhost 2>&1 | Tee-Object -FilePath $LogFile
} finally {
  Pop-Location
}
