@echo off
setlocal
cd /d "%~dp0"

if not exist node_modules (
  call npm install
)

start "Infinity World AI Server" /min cmd /c "npm run dev:server"
timeout /t 3 /nobreak >nul

where godot >nul 2>&1
if %ERRORLEVEL%==0 (
  godot --path "%~dp0godot_project"
) else (
  echo Launch Godot 4 and open "%~dp0godot_project\project.godot"
  pause
)
