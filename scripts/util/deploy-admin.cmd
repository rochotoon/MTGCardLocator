@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0deploy-admin.ps1"
exit /b %errorlevel%
