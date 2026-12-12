<#
.SYNOPSIS
  Production Build for MTGCardLocatorAdmin (Urza's Vault)
  Runs full TypeScript check + Vite bundle + Brotli compression.
#>
$ErrorActionPreference = 'Stop'
$sw = [System.Diagnostics.Stopwatch]::StartNew()

$RepoRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
$AdminDir = Join-Path $RepoRoot "MTGCardLocatorAdmin"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [Admin] MTGCardLocatorAdmin - Full Production Build" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

Push-Location $AdminDir
try {
  Write-Host "[1/2] Verifying TypeScript types..." -ForegroundColor Yellow
  pnpm run typecheck
  Write-Host "[2/2] Generating production assets..." -ForegroundColor Yellow
  pnpm run build:prod
} finally {
  Pop-Location
}

$sw.Stop()
Write-Host ""
Write-Host "[Admin] Production build completed in $([Math]::Round($sw.Elapsed.TotalSeconds, 2)) seconds!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Cyan
