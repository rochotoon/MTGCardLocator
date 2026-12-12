@echo off
setlocal
set MODE=%1
if "%MODE%"=="" set MODE=fast
set TARGET_APP=%2
if "%TARGET_APP%"=="" set TARGET_APP=admin

set SCRIPT_DIR=%~dp0
set REPO_ROOT=%SCRIPT_DIR%..

echo ==========================================================
echo  MTGCardLocator Fast Build Runner
echo  App:  [%TARGET_APP%]
echo  Mode: [%MODE%]
echo ==========================================================

if "%TARGET_APP%"=="admin" goto build_admin
if "%TARGET_APP%"=="public" goto build_public
if "%TARGET_APP%"=="all" goto build_all

echo Invalid target app "%TARGET_APP%". Usage: fast-build.cmd [fast^|quick^|prod^|typecheck] [admin^|public^|all]
goto done

:build_admin
echo [*] Targeting MTGCardLocatorAdmin...
cd /d "%REPO_ROOT%\MTGCardLocatorAdmin" || exit /b 1
goto execute_mode

:build_public
echo [*] Targeting MTGCardLocatorPublic...
cd /d "%REPO_ROOT%\MTGCardLocatorPublic" || exit /b 1
goto execute_mode

:build_all
echo [*] Building MTGCardLocatorAdmin...
cd /d "%REPO_ROOT%\MTGCardLocatorAdmin" || exit /b 1
if "%MODE%"=="fast" call pnpm run build:fast
if "%MODE%"=="quick" call pnpm run build:quick
if "%MODE%"=="typecheck" call pnpm run typecheck
if "%MODE%"=="prod" call pnpm run build
echo [*] Building MTGCardLocatorPublic...
cd /d "%REPO_ROOT%\MTGCardLocatorPublic" || exit /b 1
if "%MODE%"=="fast" call pnpm run build:fast
if "%MODE%"=="quick" call pnpm run build:quick
if "%MODE%"=="typecheck" call pnpm run typecheck
if "%MODE%"=="prod" call pnpm run build
goto done

:execute_mode
if "%MODE%"=="fast" (
    echo [*] Running Ultra-Fast Build [skipping vue-tsc and Brotli]...
    call pnpm run build:fast
    goto done
)
if "%MODE%"=="quick" (
    echo [*] Running Quick Build [Vite bundle with Brotli for large chunks]...
    call pnpm run build:quick
    goto done
)
if "%MODE%"=="typecheck" (
    echo [*] Running TypeScript Check only [vue-tsc --noEmit]...
    call pnpm run typecheck
    goto done
)
if "%MODE%"=="prod" (
    echo [*] Running Full Production Build [vue-tsc + Vite + Brotli]...
    call pnpm run build
    goto done
)
echo Unknown mode "%MODE%". Usage: fast-build.cmd [fast ^| quick ^| typecheck ^| prod] [admin ^| public ^| all]

:done
echo ==========================================================
