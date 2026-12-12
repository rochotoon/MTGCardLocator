<#
.SYNOPSIS
  MTGCardLocator Unified Operations Menu (3-Domain Architecture)
  Interactive runner for builds, Cloudflare Workers deploys, audits, and diagnostics:
  - @urza/shared (packages/shared)
  - Entry Point (urzasvault.online) & Admin Portal (admin.urzasvault.online)
  - Public Storefront (store.urzasvault.online)
#>
$ErrorActionPreference = 'Continue'

$RepoRoot = if (Test-Path "$PSScriptRoot\..\MTGCardLocatorAdmin") {
  (Resolve-Path "$PSScriptRoot\..").Path
} elseif (Test-Path "$PSScriptRoot\MTGCardLocatorAdmin") {
  (Resolve-Path "$PSScriptRoot").Path
} else {
  (Get-Location).Path
}

$AdminDir  = Join-Path $RepoRoot "MTGCardLocatorAdmin"
$PublicDir = Join-Path $RepoRoot "MTGCardLocatorPublic"
$SharedDir = Join-Path $RepoRoot "packages\shared"
$UtilDir   = Join-Path $RepoRoot "scripts\util"

function Show-MenuHeader {
  Clear-Host
  Write-Host "========================================================================" -ForegroundColor Cyan
  Write-Host "       MTG Card Locator - Centro de Operaciones Unificado" -ForegroundColor White
  Write-Host "========================================================================" -ForegroundColor Cyan
  Write-Host ""
  Write-Host "  [ @urza/shared (PAQUETE COMPARTIDO) ]" -ForegroundColor Yellow
  Write-Host "   1. Verificar/Compilar @urza/shared (tsc --noEmit)"
  Write-Host ""
  Write-Host "  [ ADMIN & ENTRY (admin.urzasvault.online + urzasvault.online) ]" -ForegroundColor Yellow
  Write-Host "   2. Compilar Admin/Entry - Modo Rapido (vite build --mode fast)"
  Write-Host "   3. Compilar Admin/Entry - Modo Produccion (typecheck + Vite + Brotli)"
  Write-Host "   4. Desplegar Worker Admin (admin.urzasvault.online, SOLO deploy)"
  Write-Host "   5. Desplegar Worker Entry (urzasvault.online, SOLO deploy)"
  Write-Host "   6. Desplegar Entry + Admin juntos (SOLO deploy)"
  Write-Host ""
  Write-Host "  [ TIENDA PUBLICA (store.urzasvault.online) ]" -ForegroundColor Yellow
  Write-Host "   7. Compilar Public - Modo Rapido (vite build --mode fast)"
  Write-Host "   8. Compilar Public - Modo Produccion (typecheck + Vite + Brotli)"
  Write-Host "   9. Desplegar Worker Store (store.urzasvault.online, SOLO deploy)"
  Write-Host ""
  Write-Host "  [ FLUJO COMPLETO 3 DOMINIOS ]" -ForegroundColor Yellow
  Write-Host "  10. Compilar Todo (Shared typecheck -> Admin Prod -> Public Prod)"
  Write-Host "  11. Desplegar Todo a Cloudflare (Entry + Admin + Store, SOLO deploy)"
  Write-Host "  12. Build Produccion + Deploy Completo (Shared -> Build -> 3 Workers)"
  Write-Host ""
  Write-Host "  [ AUDITORIA Y MANTENIMIENTO ]" -ForegroundColor Yellow
  Write-Host "  13. Escanear lineas de codigo (< 300) en Admin, Public y Shared"
  Write-Host "  14. Ejecutar Diagnostico de Frontend Builder"
  Write-Host "  15. Limpiar caches (Vite, tsbuildinfo, .wrangler y carpetas dist)"
  Write-Host ""
  Write-Host "   0. Salir" -ForegroundColor DarkGray
  Write-Host "========================================================================" -ForegroundColor Cyan
}

function Invoke-PnpmInDir([string]$Dir, [string[]]$PnpmArgs) {
  if (-not (Test-Path $Dir)) {
    throw "Directorio no encontrado: $Dir"
  }
  Push-Location $Dir
  try {
    $global:LASTEXITCODE = 0
    & pnpm @PnpmArgs
    if ($LASTEXITCODE -ne 0) {
      throw "Fallo 'pnpm $($PnpmArgs -join ' ')' en $Dir (exit code $LASTEXITCODE)"
    }
  } finally {
    Pop-Location
  }
}

function Run-TimedAction([string]$Label, [scriptblock]$Action) {
  Write-Host "`n>>> Iniciando: $Label" -ForegroundColor Cyan
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  try {
    & $Action
    $sw.Stop()
    Write-Host "`n>>> Accion completada en $([Math]::Round($sw.Elapsed.TotalSeconds, 2))s." -ForegroundColor Green
  } catch {
    $sw.Stop()
    Write-Host "`n[ERROR] Fallo en '$Label': $($_.Exception.Message)" -ForegroundColor Red
  }
}

function Scan-Lines([string]$TargetFolder, [string]$Title) {
  $target = Join-Path $TargetFolder "src"
  if (-not (Test-Path $target)) {
    Write-Host "[ERROR] Carpeta no encontrada: $target" -ForegroundColor Red
    return
  }
  Write-Host "`nEscaneando [$Title]: $target" -ForegroundColor Cyan
  $exts = @('*.vue', '*.ts', '*.js', '*.css', '*.scss')
  $files = Get-ChildItem -Path $target -Recurse -File -Include $exts | Where-Object {
    $_.FullName -notmatch '\\node_modules\\' -and $_.FullName -notmatch '\\dist\\'
  }
  $over = @()
  $all = @()
  foreach ($f in $files) {
    $len = (Get-Content $f.FullName).Length
    $rel = $f.FullName.Replace($RepoRoot + "\", "")
    $obj = [PSCustomObject]@{ Lines = $len; File = $f.Name; Path = $rel }
    $all += $obj
    if ($len -gt 300) { $over += $obj }
  }
  if ($over.Count -gt 0) {
    Write-Host "`n[!] ALERTA ($Title): $($over.Count) archivo(s) superan 300 lineas:" -ForegroundColor Red
    $over | Sort-Object Lines -Descending | Format-Table -AutoSize
  } else {
    Write-Host "[OK] ($Title) Todos los archivos tienen <= 300 lineas!" -ForegroundColor Green
  }
  Write-Host "Top 10 archivos mas grandes ($Title):" -ForegroundColor Yellow
  $all | Sort-Object Lines -Descending | Select-Object -First 10 | Format-Table -AutoSize
}

function Build-AllProd {
  Write-Host "[1/3] Verificando @urza/shared..." -ForegroundColor Yellow
  Invoke-PnpmInDir $SharedDir @('run', 'typecheck')
  Write-Host "[2/3] Compilando Admin/Entry (produccion)..." -ForegroundColor Yellow
  Invoke-PnpmInDir $AdminDir @('run', 'build:prod')
  Write-Host "[3/3] Compilando Public Store (produccion)..." -ForegroundColor Yellow
  Invoke-PnpmInDir $PublicDir @('run', 'build:prod')
}

function Deploy-AllWorkers {
  Write-Host "[1/3] Desplegando Worker 'urzasvault' (urzasvault.online Entry Point)..." -ForegroundColor Yellow
  Invoke-PnpmInDir $AdminDir @('run', 'deploy:cf:entry')
  Write-Host "[2/3] Desplegando Worker 'admin' (admin.urzasvault.online)..." -ForegroundColor Yellow
  Invoke-PnpmInDir $AdminDir @('run', 'deploy:cf')
  Write-Host "[3/3] Desplegando Worker 'store' (store.urzasvault.online)..." -ForegroundColor Yellow
  Invoke-PnpmInDir $PublicDir @('run', 'deploy:cf')
}

do {
  Show-MenuHeader
  $choice = (Read-Host " Selecciona una opcion [0-15]").Trim()

  switch ($choice) {
    '1'  { Run-TimedAction "Verificar/Compilar @urza/shared" { Invoke-PnpmInDir $SharedDir @('run', 'typecheck') } }
    '2'  { Run-TimedAction "Compilar Admin/Entry (Modo Rapido)" { Invoke-PnpmInDir $AdminDir @('run', 'build:fast') } }
    '3'  { Run-TimedAction "Compilar Admin/Entry (Produccion)" { Invoke-PnpmInDir $AdminDir @('run', 'build:prod') } }
    '4'  { Run-TimedAction "Desplegar Worker Admin (admin.urzasvault.online)" { Invoke-PnpmInDir $AdminDir @('run', 'deploy:cf') } }
    '5'  { Run-TimedAction "Desplegar Worker Entry (urzasvault.online)" { Invoke-PnpmInDir $AdminDir @('run', 'deploy:cf:entry') } }
    '6'  {
      Run-TimedAction "Desplegar Workers Entry + Admin" {
        Invoke-PnpmInDir $AdminDir @('run', 'deploy:cf:entry')
        Invoke-PnpmInDir $AdminDir @('run', 'deploy:cf')
      }
    }
    '7'  { Run-TimedAction "Compilar Public Store (Modo Rapido)" { Invoke-PnpmInDir $PublicDir @('run', 'build:fast') } }
    '8'  { Run-TimedAction "Compilar Public Store (Produccion)" { Invoke-PnpmInDir $PublicDir @('run', 'build:prod') } }
    '9'  { Run-TimedAction "Desplegar Worker Store (store.urzasvault.online)" { Invoke-PnpmInDir $PublicDir @('run', 'deploy:cf') } }
    '10' { Run-TimedAction "Compilar Todo (Shared -> Admin -> Public)" { Build-AllProd } }
    '11' { Run-TimedAction "Desplegar Todo (Entry + Admin + Store)" { Deploy-AllWorkers } }
    '12' { Run-TimedAction "Build Produccion + Deploy Completo (3 Dominios)" { Build-AllProd; Deploy-AllWorkers } }
    '13' {
      Run-TimedAction "Auditoria de Lineas (Admin, Public y Shared)" {
        Scan-Lines -TargetFolder $AdminDir -Title "MTGCardLocatorAdmin"
        Scan-Lines -TargetFolder $PublicDir -Title "MTGCardLocatorPublic"
        Scan-Lines -TargetFolder $SharedDir -Title "packages/shared"
      }
    }
    '14' {
      Run-TimedAction "Diagnostico de Frontend" {
        $diagScript = Join-Path $UtilDir "frontend_builder_diagnostics.ps1"
        if (Test-Path $diagScript) { & $diagScript -Action Diagnose }
      }
    }
    '15' {
      Run-TimedAction "Limpiar caches y dist" {
        foreach ($sub in @("dist", "node_modules\.vite", "node_modules\.tmp", ".wrangler")) {
          Remove-Item (Join-Path $AdminDir $sub) -Recurse -Force -ErrorAction SilentlyContinue
          Remove-Item (Join-Path $PublicDir $sub) -Recurse -Force -ErrorAction SilentlyContinue
        }
        Remove-Item (Join-Path $SharedDir "node_modules\.tmp") -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Caches, .wrangler y carpetas dist limpiadas." -ForegroundColor Green
      }
    }
    '0'  {
      Write-Host "`nSaliendo del menu. Hasta luego!`n" -ForegroundColor Cyan
      break
    }
    default {
      Write-Host "`nOpcion no valida. Presiona Enter para intentar de nuevo." -ForegroundColor Red
    }
  }

  if ($choice -ne '0') {
    Write-Host ""
    Write-Host "Presiona Enter para volver al menu principal..." -ForegroundColor DarkGray
    [void][System.Console]::ReadLine()
  }
} while ($choice -ne '0')
