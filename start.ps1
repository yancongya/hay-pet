param(
  [int]$WebPort = 5180,
  [int]$FlutterPort = 5190
)

$ErrorActionPreference = "Stop"

$RepoRoot = $PSScriptRoot
$ServerDir = Join-Path $RepoRoot "server"
$FrontendDir = Join-Path $RepoRoot "frontend"
$FlutterLauncher = Join-Path $RepoRoot "scripts\flutter-launch.ps1"

function Initialize-PathEnvironment {
  $merged = @()
  foreach ($name in @('Path', 'PATH')) {
    $value = [Environment]::GetEnvironmentVariable($name, 'Process')
    if ([string]::IsNullOrWhiteSpace($value)) {
      continue
    }
    $merged += $value -split ';'
  }

  $deduped = $merged |
    Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
    Select-Object -Unique

  $joined = ($deduped -join ';')
  if (-not [string]::IsNullOrWhiteSpace($joined)) {
    $env:Path = $joined
    [Environment]::SetEnvironmentVariable('Path', $joined, 'Process')
    [Environment]::SetEnvironmentVariable('PATH', $joined, 'Process')
  }
}

Write-Host "Starting Hay!Pet..." -ForegroundColor Cyan
Initialize-PathEnvironment

Start-Process -FilePath "python" -ArgumentList "server.py" -WorkingDirectory $ServerDir -WindowStyle Minimized
Write-Host "[OK] Backend  -> http://localhost:8080" -ForegroundColor Green

Start-Process -FilePath "node" -ArgumentList "node_modules/vite/bin/vite.js --port $WebPort" -WorkingDirectory $FrontendDir -WindowStyle Minimized
Write-Host "[OK] Frontend -> http://localhost:$WebPort" -ForegroundColor Green

if (Test-Path $FlutterLauncher) {
  Start-Process -FilePath "powershell.exe" -ArgumentList @(
    "-ExecutionPolicy", "Bypass",
    "-File", $FlutterLauncher,
    "-Port", $FlutterPort
  ) -WorkingDirectory $RepoRoot -WindowStyle Normal
  Write-Host "[OK] Flutter preview -> http://localhost:$FlutterPort" -ForegroundColor Green
} else {
  Write-Host "[WARN] Flutter launcher missing: $FlutterLauncher" -ForegroundColor Yellow
}

Start-Sleep -Seconds 3
Write-Host "`nDone!" -ForegroundColor Yellow
Write-Host "Web:     http://localhost:$WebPort" -ForegroundColor Yellow
Write-Host "Flutter preview: http://localhost:$FlutterPort" -ForegroundColor Yellow
