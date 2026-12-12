<#
.SYNOPSIS
  Production Build for MTGCardLocatorPublic (Public Storefront)
  Runs full TypeScript check + Vite bundle + Brotli compression.
#>
$ErrorActionPreference = 'Stop'
$sw = [System.Diagnostics.Stopwatch]::StartNew()

$RepoRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
$PublicDir = Join-Path $RepoRoot "MTGCardLocatorPublic"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [Public] MTGCardLocatorPublic - Full Production Build" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

Push-Location $PublicDir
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
Write-Host "[Public] Production build completed in $([Math]::Round($sw.Elapsed.TotalSeconds, 2)) seconds!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Cyan
