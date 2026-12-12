<#
.SYNOPSIS
  Deploy MTGCardLocatorPublic (store.urzasvault.online) to Cloudflare Workers.
  Runs wrangler deploy ONLY (no build).
#>
$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
$PublicDir = Join-Path $RepoRoot "MTGCardLocatorPublic"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [Public] Deploying store.urzasvault.online (No Build)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

Push-Location $PublicDir
try {
  Write-Host "[*] Executing wrangler deploy..." -ForegroundColor Yellow
  pnpm run deploy:cf
} finally {
  Pop-Location
}

Write-Host ""
Write-Host "[Public] Deployment process finished!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Cyan
