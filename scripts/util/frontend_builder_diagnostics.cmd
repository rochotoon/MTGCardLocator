@echo off
setlocal enabledelayedexpansion

:: ========================================================================
::  MTGCardLocator - Frontend Builder Diagnostics & Optimizer
:: ========================================================================
::  Usage:
::    scripts\frontend_builder_diagnostics.cmd              (Interactive Menu)
::    scripts\frontend_builder_diagnostics.cmd --diagnose   (Run checks and report)
::    scripts\frontend_builder_diagnostics.cmd --clean      (Fast wipe .vite & .tmp)
::    scripts\frontend_builder_diagnostics.cmd --fix-all    (Run all automated fixes)
::    scripts\frontend_builder_diagnostics.cmd --benchmark  (Benchmark build speed)
:: ========================================================================

set "SCRIPT_DIR=%~dp0"
set "PROJECT_ROOT=%SCRIPT_DIR%.."
set "PS_SCRIPT=%SCRIPT_DIR%frontend_builder_diagnostics.ps1"

cd /d "%PROJECT_ROOT%"

:: Direct fast clean path (Native cmd: executes in milliseconds)
if /i "%~1"=="--clean" goto :FAST_CLEAN
if /i "%~1"=="-c" goto :FAST_CLEAN

set ACTION=Menu
if /i "%~1"=="--diagnose" set ACTION=Diagnose
if /i "%~1"=="-d" set ACTION=Diagnose
if /i "%~1"=="--fix-all" set ACTION=FixAll
if /i "%~1"=="-f" set ACTION=FixAll
if /i "%~1"=="--benchmark" set ACTION=Benchmark
if /i "%~1"=="-b" set ACTION=Benchmark

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" -Action "%ACTION%"
goto :EOF

:FAST_CLEAN
echo ========================================================================
echo   FAST CLEANING VITE AND TYPESCRIPT BUILD CACHES
echo ========================================================================
if exist "node_modules\.vite" (
    echo   [CLEANING] Removing node_modules\.vite...
    rd /s /q "node_modules\.vite" 2>nul
)
if exist "node_modules\.tmp" (
    echo   [CLEANING] Removing node_modules\.tmp...
    rd /s /q "node_modules\.tmp" 2>nul
)
if exist "node_modules\.cache" (
    echo   [CLEANING] Removing node_modules\.cache...
    rd /s /q "node_modules\.cache" 2>nul
)
if exist "dist" (
    echo   [CLEANING] Removing dist...
    rd /s /q "dist" 2>nul
)
if exist ".wrangler" (
    echo   [CLEANING] Removing .wrangler...
    rd /s /q ".wrangler" 2>nul
)
echo   [OK] Caches purged successfully!
echo ========================================================================
goto :EOF
