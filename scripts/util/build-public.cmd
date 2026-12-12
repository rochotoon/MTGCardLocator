@echo off
setlocal
echo ==========================================================
echo  [Public] MTGCardLocatorPublic - Fast Build
echo ==========================================================

cd /d "%~dp0..\MTGCardLocatorPublic" || exit /b 1
call pnpm run build:fast

echo ==========================================================
