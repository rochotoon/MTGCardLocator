@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scan-lines-public.ps1"
