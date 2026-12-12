<#
.SYNOPSIS
  Deploy Entry Point (urzasvault) & Admin Portal (admin) to Cloudflare Workers.
  Runs wrangler deploy ONLY (no build).
#>
$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
$AdminDir = Join-Path $RepoRoot "MTGCardLocatorAdmin"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [Cloudflare] Deploying Admin & Entry Workers (No Build)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

Push-Location $AdminDir
try {
  Write-Host "[1/2] Deploying Worker 'admin' (admin.urzasvault.online)..." -ForegroundColor Yellow
  pnpm exec wrangler deploy
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

  Write-Host "[2/2] Deploying Worker 'urzasvault' (urzasvault.online Entry Point)..." -ForegroundColor Yellow
  pnpm exec wrangler deploy --config wrangler.entry.toml
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
  Pop-Location
}

Write-Host ""
Write-Host "[Cloudflare] Admin & Entry Workers deployed!" -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor Cyan
