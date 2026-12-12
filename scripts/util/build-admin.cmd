@echo off
setlocal
echo ==========================================================
echo  [Admin] MTGCardLocatorAdmin - Fast Build
echo ==========================================================

cd /d "%~dp0..\MTGCardLocatorAdmin" || exit /b 1
call pnpm run build:fast

echo ==========================================================
