Write-Host "Starting Hay!Pet..." -ForegroundColor Cyan

Start-Process -FilePath "python" -ArgumentList "server.py" -WorkingDirectory "$PSScriptRoot\server" -WindowStyle Minimized
Write-Host "[OK] Backend  -> http://localhost:8080" -ForegroundColor Green

Start-Process -FilePath "node" -ArgumentList "node_modules/vite/bin/vite.js --port 5180" -WorkingDirectory "$PSScriptRoot\frontend" -WindowStyle Minimized
Write-Host "[OK] Frontend -> http://localhost:5180" -ForegroundColor Green

Start-Sleep -Seconds 3
Write-Host "`nDone! Open http://localhost:5180 in your browser." -ForegroundColor Yellow
