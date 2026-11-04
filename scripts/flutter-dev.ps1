param(
  [int]$Port = 5190,
  [ValidateSet("web-server", "chrome")]
  [string]$Mode = "web-server",
  [switch]$Restart,
  [switch]$Check,
  [switch]$RefreshDeps,
  [switch]$RealData,
  [switch]$Demo
)

$ErrorActionPreference = "Stop"
if ($Demo -and $RealData) { throw 'Choose either -Demo or -RealData.' }

$RepoRoot = Split-Path -Parent $PSScriptRoot
$FlutterDir = Join-Path $RepoRoot "flutter"
$FlutterBin = $env:HAYPET_FLUTTER_BIN
if ([string]::IsNullOrWhiteSpace($FlutterBin)) {
  $flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
  if ($null -ne $flutterCmd) {
    $FlutterBin = Split-Path -Parent $flutterCmd.Source
  }
  elseif (Test-Path 'F:\dev\flutter-sdk\flutter\bin\flutter.bat') {
    $FlutterBin = 'F:\dev\flutter-sdk\flutter\bin'
  }
}
$LogFile = Join-Path $env:TEMP "haypet-flutter-run.log"
$ErrFile = Join-Path $env:TEMP "haypet-flutter-run.err.log"

if ([string]::IsNullOrWhiteSpace($FlutterBin) -or !(Test-Path (Join-Path $FlutterBin "flutter.bat"))) {
  throw "Flutter SDK not found. Set HAYPET_FLUTTER_BIN or add flutter to PATH."
}

$env:Path = "$FlutterBin;$env:Path"

function Get-PortProcessIds {
  param([int]$TargetPort)
  $netstat = Join-Path $env:SystemRoot "System32\netstat.exe"
  $lines = & $netstat -ano | Select-String ":$TargetPort\s"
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
New-Item -ItemType File -Path $LogFile -Force | Out-Null
New-Item -ItemType File -Path $ErrFile -Force | Out-Null

Push-Location $FlutterDir
try {
  $PackageConfig = Join-Path $FlutterDir ".dart_tool\package_config.json"
  if ($RefreshDeps -or !(Test-Path $PackageConfig)) {
    Add-Content -Path $LogFile -Value "running pub get: $(Get-Date -Format o)"
    flutter pub get
  }
  Add-Content -Path $LogFile -Value "starting flutter run ($Mode): $(Get-Date -Format o)"
  Write-Host "Starting Flutter $Mode preview at http://localhost:$Port ..."
  Write-Host "Logs: $LogFile"
  $device = if ($Mode -eq "chrome") { "chrome" } else { "web-server" }
  $demoPreview = if ($Demo) { "true" } else { "false" }
  flutter run -d $device --web-port $Port --web-hostname localhost --dart-define=HAYPET_DEMO_PREVIEW=$demoPreview 2>&1 | Tee-Object -FilePath $LogFile
} catch {
  Add-Content -Path $ErrFile -Value $_
  throw
} finally {
  Pop-Location
}
