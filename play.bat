@echo off
cd /d "%~dp0"
git pull origin master
if errorlevel 1 (
  echo Update failed. Send Claude the message above.
  pause
  exit /b 1
)
rojo serve
pause
