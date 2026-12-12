@echo off
setlocal
echo ==========================================================
echo  [Public] MTGCardLocatorPublic - Production Build
echo ==========================================================

cd /d "%~dp0..\MTGCardLocatorPublic" || exit /b 1
echo [*] Typecheck + Production Bundle...
call pnpm run build:prod

echo ==========================================================
