@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup-mounts.ps1" %*
if errorlevel 1 pause