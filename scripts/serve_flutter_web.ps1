param(
  [int]$Port = 5190
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent $PSScriptRoot
$WebDir = Join-Path $RepoRoot "flutter\build\web"
$Python = "C:\Users\Administrator\AppData\Local\Programs\Python\Python313\python.exe"
$OutLog = Join-Path $WebDir "server.out.log"
$ErrLog = Join-Path $WebDir "server.err.log"

if (!(Test-Path $Python)) {
  throw "Python not found at $Python"
}
if (!(Test-Path $WebDir)) {
  throw "Web build not found at $WebDir"
}

Push-Location $WebDir
try {
  & $Python -m http.server $Port --bind 127.0.0.1 1>> $OutLog 2>> $ErrLog
} finally {
  Pop-Location
}
