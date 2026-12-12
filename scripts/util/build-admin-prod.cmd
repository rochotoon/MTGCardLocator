@echo off
setlocal
echo ==========================================================
echo  [Admin] MTGCardLocatorAdmin - Production Build
echo ==========================================================

cd /d "%~dp0..\MTGCardLocatorAdmin" || exit /b 1
echo [*] Typecheck + Production Bundle...
call pnpm run build:prod

echo ==========================================================
