<#
.SYNOPSIS
  Scan code files in MTGCardLocatorAdmin and report line counts.
  Flags files exceeding the 300-line standard.
#>
$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
$TargetDir = Join-Path $RepoRoot "MTGCardLocatorAdmin\src"

if (-not (Test-Path $TargetDir)) {
  Write-Error "Target directory not found: $TargetDir"
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " [Admin] Scanning line counts in: MTGCardLocatorAdmin/src" -ForegroundColor Cyan
Write-Host " Standard: Max 300 lines per file (Vue, TS, JS, CSS, SCSS)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

$extensions = @('*.vue', '*.ts', '*.js', '*.css', '*.scss')
$files = Get-ChildItem -Path $TargetDir -Recurse -File -Include $extensions | Where-Object {
  $_.FullName -notmatch '\\node_modules\\' -and $_.FullName -notmatch '\\dist\\'
}

$results = @()
$overLimit = @()

foreach ($file in $files) {
  $lines = (Get-Content $file.FullName).Length
  $relPath = $file.FullName.Replace($RepoRoot + "\", "")
  $item = [PSCustomObject]@{
    Lines = $lines
    File  = $file.Name
    Path  = $relPath
  }
  $results += $item
  if ($lines -gt 300) {
    $overLimit += $item
  }
}

$sorted = $results | Sort-Object -Property Lines -Descending

if ($overLimit.Count -gt 0) {
  Write-Host "`n[!] ALERTA: $($overLimit.Count) archivo(s) superan el limite de 300 lineas:" -ForegroundColor Red
  $overLimit | Format-Table -Property Lines, File, Path -AutoSize
} else {
  Write-Host "`n[OK] Excelente: Todos los archivos cumplen la regla de < 300 lineas!" -ForegroundColor Green
}

Write-Host "`nTop 15 archivos mas grandes en MTGCardLocatorAdmin:" -ForegroundColor Yellow
$sorted | Select-Object -First 15 | Format-Table -Property Lines, File, Path -AutoSize

Write-Host "Total archivos escaneados: $($results.Count)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
