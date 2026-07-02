param(
  [int]$Port = 5190
)

$ErrorActionPreference = "Stop"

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
$BuildDir = Join-Path $FlutterDir "build\web"
$StopScript = Join-Path $PSScriptRoot "flutter-stop.ps1"
$OutLog = Join-Path $FlutterDir "flutter-static.out.log"
$ErrLog = Join-Path $FlutterDir "flutter-static.err.log"

if ([string]::IsNullOrWhiteSpace($FlutterBin) -or !(Test-Path (Join-Path $FlutterBin "flutter.bat"))) {
  throw "Flutter SDK not found. Set HAYPET_FLUTTER_BIN or add flutter to PATH."
}

$env:Path = "$FlutterBin;$env:Path"

if (Test-Path $StopScript) {
  & powershell.exe -ExecutionPolicy Bypass -File $StopScript -Port $Port | Out-Null
}

Remove-Item $OutLog, $ErrLog -Force -ErrorAction SilentlyContinue

Push-Location $FlutterDir
try {
  flutter build web --debug --pwa-strategy=none
  if (!(Test-Path $BuildDir)) {
    throw "Flutter web build output not found at $BuildDir"
  }
  Write-Host "Serving Flutter web build at http://127.0.0.1:$Port ..."
  python -m http.server $Port --bind 127.0.0.1 --directory $BuildDir 1>> $OutLog 2>> $ErrLog
} finally {
  Pop-Location
}
