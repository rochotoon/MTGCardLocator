<#
.SYNOPSIS
  Fast Build for MTGCardLocatorAdmin (Urza's Vault)
  No parameters needed. Runs instantly.
#>
$ErrorActionPreference = 'Stop'
$sw = [System.Diagnostics.Stopwatch]::StartNew()

$RepoRoot = (Resolve-Path "$PSScriptRoot\..").Path
$AdminDir = Join-Path $RepoRoot "MTGCardLocatorAdmin"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [Admin] MTGCardLocatorAdmin - Fast Build (Vite)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

Push-Location $AdminDir
try {
  pnpm run build:fast
} finally {
  Pop-Location
}

$sw.Stop()
Write-Host ""
Write-Host "[Admin] Build completed in $([Math]::Round($sw.Elapsed.TotalSeconds, 2)) seconds!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Cyan
