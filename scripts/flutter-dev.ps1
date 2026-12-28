param(
  [int]$Port = 5190,
  [ValidateSet("web-server", "chrome", "android")]
  [string]$Mode = "web-server",
  [switch]$Restart,
  [switch]$Check,
  [switch]$RefreshDeps,
  [switch]$RealData,
  [switch]$Demo,
  [string]$DeviceId,
  [switch]$Attach,
  [switch]$Machine,
  [switch]$AutoReload
)

$ErrorActionPreference = "Stop"
if ($Demo -and $RealData) { throw 'Choose either -Demo or -RealData.' }
if ($AutoReload -and ($Mode -ne 'android' -or !$Attach -or $Machine -or $RefreshDeps)) { throw '-AutoReload requires -Mode android -Attach (no -Machine or -RefreshDeps); it never installs or rebuilds.' }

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

# Android development only: the existing Gradle debug build uses .dev and
# HeyPet DEV. The production package is never installed or attached here.
if ($Mode -eq "android") {
  if ($Restart) { throw 'Use R (hot restart) in the running Flutter session, not -Restart.' }
  if ([string]::IsNullOrWhiteSpace($DeviceId) -or $DeviceId -notmatch '^[A-Za-z0-9_.:-]+$') {
    throw 'Specify an explicit authorized ADB device with -DeviceId.'
  }
  $sdk = if ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } elseif ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA "Android\sdk" }
  $adb = Join-Path $sdk "platform-tools\adb.exe"
  if (!(Test-Path -LiteralPath $adb)) { throw 'Android SDK platform-tools unavailable.' }
  $line = @(& $adb devices -l | Where-Object { $_ -match ('^' + [regex]::Escape($DeviceId) + '\s+device\s') })
  if ($line.Count -ne 1) { throw 'Selected device is absent or USB debugging is not authorized.' }
  $gradle = Get-Content -LiteralPath (Join-Path $FlutterDir "android\app\build.gradle.kts") -Raw
  if ($gradle -notmatch 'applicationIdSuffix\s*=\s*"\.dev"' -or $gradle -notmatch 'HeyPet DEV') {
    throw 'Debug application identity is not isolated; refusing to run.'
  }
  $installed = @(& $adb -s $DeviceId shell pm path io.github.yancongya.heypet.dev)
  if ($Check) {
    [ordered]@{ device=$DeviceId; package="io.github.yancongya.heypet.dev"; devInstalled=($installed -match "^package:").Count -gt 0; releaseInstall=$false } | ConvertTo-Json
    return
  }
  $flutterExe = Join-Path $FlutterBin "flutter.bat"
  $runArgs = if ($Attach) {
    if (-not ($installed -match "^package:")) { throw 'HeyPet DEV is not installed; run without -Attach once.' }
    @("attach","-d",$DeviceId,"--app-id","io.github.yancongya.heypet.dev")
  } else {
    @("run","-d",$DeviceId,"--debug","--dart-define=HAYPET_DEMO_PREVIEW=$($Demo.IsPresent.ToString().ToLowerInvariant())")
  }
  if ($AutoReload) {
    $python = Get-Command python -ErrorAction Stop
    & $python.Source (Join-Path $PSScriptRoot "flutter_auto_reload.py") --flutter $flutterExe --adb $adb --device $DeviceId --root $FlutterDir --pause-file (Join-Path $RepoRoot "output\qa-runtime\flutter-auto-reload.pause") --status-file (Join-Path $RepoRoot "output\qa-runtime\flutter-auto-reload-status.json")
    if ($LASTEXITCODE -ne 0) { throw "Automatic DEV reload session exited with code $LASTEXITCODE" }
    return
  }
  if ($Machine) { $runArgs += "--machine" }
  Push-Location $FlutterDir
  try {
    if ($RefreshDeps) { & $flutterExe pub get; if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency resolution failed.' } }
    # Keep the process attached so r/R or app.restart commands can be sent
    # to stdin; do not pipe through Tee-Object in machine mode.
    & $flutterExe @runArgs
    if ($LASTEXITCODE -ne 0) { throw "Flutter debug session ended with exit code $LASTEXITCODE" }
  } finally {
    Pop-Location
  }
  return
}
if ($DeviceId -or $Attach -or $Machine) { throw '-DeviceId, -Attach and -Machine require -Mode android.' }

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
