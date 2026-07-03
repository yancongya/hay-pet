param(
  [int]$Port = 5190
)

$ErrorActionPreference = "Stop"

$netstat = Join-Path $env:SystemRoot "System32\netstat.exe"
$lines = & $netstat -ano | Select-String ":$Port\s"
$pids = @()
foreach ($line in $lines) {
  if ($line.Line -match "LISTENING\s+(\d+)$") {
    $pids += [int]$Matches[1]
  }
}

$pids = @($pids | Select-Object -Unique)
if ($pids.Count -eq 0) {
  Write-Host "No process is listening on port $Port."
  exit 0
}

foreach ($processId in $pids) {
  Stop-Process -Id $processId -Force -ErrorAction SilentlyContinue
  Write-Host "Stopped process $processId on port $Port."
}
