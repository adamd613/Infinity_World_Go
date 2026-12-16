@echo off
cd /d "%~dp0"
if exist node.exe (
  node.exe launch.mjs %*
) else (
  if not exist node_modules call npm ci
  node launch.mjs %*
)
if errorlevel 1 pause
