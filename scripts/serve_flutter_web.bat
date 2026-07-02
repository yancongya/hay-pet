@echo off
setlocal
set "REPO_ROOT=%~dp0.."
cd /d "%REPO_ROOT%\flutter\build\web"
"C:\Users\Administrator\AppData\Local\Programs\Python\Python313\python.exe" -m http.server 5190 --bind 127.0.0.1 > "%REPO_ROOT%\flutter\build\web\server.log" 2>&1
