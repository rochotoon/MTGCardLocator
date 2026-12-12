<#
.SYNOPSIS
  Fast Build Utility for MTGCardLocator Monorepo
.DESCRIPTION
  Provides accelerated Vite builds for MTGCardLocatorAdmin and MTGCardLocatorPublic
  by skipping CPU-intensive full-project typechecks (vue-tsc) and skipping redundant
  Brotli compression during local development/testing.
.PARAMETER Mode
  'fast' (default, ~2-4s), 'quick' (standard vite build ~4-6s), 'prod' (full vue-tsc + vite + brotli ~15s), 'typecheck' (only TS check)
.PARAMETER App
  'admin' (default - MTGCardLocatorAdmin), 'public' (MTGCardLocatorPublic), 'all' (builds both)
#>
param(
  [ValidateSet('fast', 'quick', 'prod', 'typecheck')]
  [string]$Mode = 'fast',
  [ValidateSet('admin', 'public', 'all')]
  [string]$App = 'admin'
)

$ErrorActionPreference = 'Stop'
$sw = [System.Diagnostics.Stopwatch]::StartNew()

# Determine root repository directory
$RepoRoot = if (Test-Path "$PSScriptRoot\..\MTGCardLocatorAdmin") {
  (Resolve-Path "$PSScriptRoot\..").Path
} elseif (Test-Path "$PSScriptRoot\MTGCardLocatorAdmin") {
  (Resolve-Path "$PSScriptRoot").Path
} else {
  (Get-Location).Path
}

function Run-AppBuild([string]$AppName, [string]$Folder) {
  $TargetDir = Join-Path $RepoRoot $Folder
  if (-not (Test-Path $TargetDir)) {
    Write-Warning "Directory $TargetDir not found. Skipping."
    return
  }

  Write-Host "==========================================================" -ForegroundColor Cyan
  Write-Host " Building [$AppName] ($Folder) - Mode: [$Mode]" -ForegroundColor Cyan
  Write-Host "==========================================================" -ForegroundColor Cyan

  Push-Location $TargetDir
  try {
    switch ($Mode) {
      'fast' {
        Write-Host "[1/1] Running Ultra-Fast Vite Build (skips vue-tsc & brotli)..." -ForegroundColor Yellow
        pnpm run build:fast
      }
      'quick' {
        Write-Host "[1/1] Running Quick Vite Build (with Brotli >10KB, skips vue-tsc)..." -ForegroundColor Yellow
        pnpm run build:quick
      }
      'prod' {
        Write-Host "[1/2] Running TypeScript Check (vue-tsc)..." -ForegroundColor Yellow
        pnpm run typecheck
        Write-Host "[2/2] Running Full Production Bundle with Brotli..." -ForegroundColor Yellow
        pnpm run build:prod
      }
      'typecheck' {
        Write-Host "[1/1] Running Type Checking only (vue-tsc --noEmit)..." -ForegroundColor Yellow
        pnpm run typecheck
      }
    }
  } finally {
    Pop-Location
  }
}

if ($App -eq 'all' -or $App -eq 'admin') {
  Run-AppBuild -AppName "Urza's Vault Admin" -Folder "MTGCardLocatorAdmin"
}

if ($App -eq 'all' -or $App -eq 'public') {
  Run-AppBuild -AppName "Public Storefront" -Folder "MTGCardLocatorPublic"
}

$sw.Stop()
Write-Host ""
Write-Host "Build finished in $([Math]::Round($sw.Elapsed.TotalSeconds, 2)) seconds!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Cyan
