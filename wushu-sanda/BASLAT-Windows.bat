@echo off
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js kurulu degil. Acilan sayfadan LTS surumunu kurup bu dosyayi tekrar calistirin.
  start https://nodejs.org
  pause
  exit /b 1
)
start "" /b cmd /c "timeout /t 2 >nul & start http://localhost:8080"
node server.js
pause
