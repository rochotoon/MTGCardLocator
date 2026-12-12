<#
.SYNOPSIS
  Fast Build for MTGCardLocatorPublic (Public Storefront)
  No parameters needed. Runs instantly.
#>
$ErrorActionPreference = 'Stop'
$sw = [System.Diagnostics.Stopwatch]::StartNew()

$RepoRoot = (Resolve-Path "$PSScriptRoot\..").Path
$PublicDir = Join-Path $RepoRoot "MTGCardLocatorPublic"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [Public] MTGCardLocatorPublic - Fast Build (Vite)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

Push-Location $PublicDir
try {
  pnpm run build:fast
} finally {
  Pop-Location
}

$sw.Stop()
Write-Host ""
Write-Host "[Public] Build completed in $([Math]::Round($sw.Elapsed.TotalSeconds, 2)) seconds!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Cyan
