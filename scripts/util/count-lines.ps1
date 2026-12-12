<#
.SYNOPSIS
    Counts lines of code across project files, enumerating name, path, and line numbers.

.DESCRIPTION
    Scans the repository (excluding node_modules, dist, .git, etc.) and outputs
    each file's name, relative path, and total line count.

.PARAMETER TargetPath
    Directory to scan. Defaults to repository root.

.PARAMETER Extensions
    File extensions to include. Defaults to Vue, TypeScript, JavaScript, CSS/SCSS, JSON, HTML.

.PARAMETER MinLines
    Minimum line threshold to display (e.g. -MinLines 200 to find files > 200 lines). Default: 0.

.PARAMETER SortBy
    Column to sort by ('Lines', 'Name', 'Path'). Defaults to 'Lines' descending.

.PARAMETER Top
    Limit output to top N files. Default: 0 (all files).

.PARAMETER CsvExportPath
    Optional path to export results as a CSV file.

.EXAMPLE
    .\scripts\count-lines.ps1
    .\scripts\count-lines.ps1 -MinLines 200
    .\scripts\count-lines.ps1 -Extensions "*.vue" -MinLines 200
    .\scripts\count-lines.ps1 -CsvExportPath "line_report.csv"
#>

[CmdletBinding()]
param(
    [string]$TargetPath = "",
    [string[]]$Extensions = @('*.vue', '*.ts', '*.js', '*.jsx', '*.tsx', '*.html', '*.css', '*.scss', '*.json'),
    [int]$MinLines = 0,
    [ValidateSet('Lines', 'Name', 'Path')]
    [string]$SortBy = 'Lines',
    [int]$Top = 0,
    [string]$CsvExportPath = ""
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($TargetPath)) {
    if (![string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $TargetPath = Split-Path -Path $PSScriptRoot -Parent
    } else {
        $TargetPath = (Get-Location).Path
    }
}

$resolvedRoot = (Resolve-Path -Path $TargetPath).Path
Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " MTGCardLocator - Conteo de Líneas de Código (LOC)" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " Directorio base : $resolvedRoot" -ForegroundColor DarkGray
Write-Host " Extensiones      : $($Extensions -join ', ')" -ForegroundColor DarkGray
if ($MinLines -gt 0) {
    Write-Host " Filtro Min Líneas: >= $MinLines líneas" -ForegroundColor Yellow
}
Write-Host ""

# Normalize extensions list (handles comma-separated strings and formats to .ext)
$cleanExtensions = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
foreach ($extItem in $Extensions) {
    if ($extItem -match ',') {
        foreach ($part in $extItem.Split(',')) {
            $trimmed = $part.Trim().TrimStart('*')
            if (-not $trimmed.StartsWith('.')) { $trimmed = ".$trimmed" }
            [void]$cleanExtensions.Add($trimmed)
        }
    } else {
        $trimmed = $extItem.Trim().TrimStart('*')
        if (-not $trimmed.StartsWith('.')) { $trimmed = ".$trimmed" }
        [void]$cleanExtensions.Add($trimmed)
    }
}

$excludeRegex = '[\\/](node_modules|dist|\.git|\.vscode|\.idea|target|coverage|\.system_generated|\.output)[\\/]'

Write-Host "Escaneando archivos..." -ForegroundColor Green
$files = Get-ChildItem -Path $resolvedRoot -Recurse -File |
    Where-Object {
        $_.FullName -notmatch $excludeRegex -and $cleanExtensions.Contains($_.Extension)
    }

$results = [System.Collections.Generic.List[PSCustomObject]]::new()
$totalLinesOverall = 0
$index = 0

foreach ($file in $files) {
    $index++
    $relativePath = $file.FullName.Substring($resolvedRoot.Length).TrimStart('\', '/')
    
    try {
        # Fast line count using StreamReader
        $lineCount = 0
        $reader = [System.IO.File]::OpenText($file.FullName)
        while ($null -ne $reader.ReadLine()) {
            $lineCount++
        }
        $reader.Close()
        $reader.Dispose()
    }
    catch {
        $lineCount = (Get-Content -Path $file.FullName -ErrorAction SilentlyContinue | Measure-Object -Line).Lines
    }

    $totalLinesOverall += $lineCount

    if ($lineCount -ge $MinLines) {
        $results.Add([PSCustomObject]@{
            "#"          = $results.Count + 1
            "Lineas"     = $lineCount
            "Archivo"    = $file.Name
            "Ruta"       = $relativePath
            "RutaCompleta" = $file.FullName
        })
    }
}

# Sorting
if ($SortBy -eq 'Lines') {
    $sorted = $results | Sort-Object -Property Lineas -Descending
} elseif ($SortBy -eq 'Name') {
    $sorted = $results | Sort-Object -Property Archivo
} else {
    $sorted = $results | Sort-Object -Property Ruta
}

# Re-number index after sort
$displayIdx = 1
foreach ($item in $sorted) {
    $item."#" = $displayIdx++
}

if ($Top -gt 0) {
    $sorted = $sorted | Select-Object -First $Top
}

# Display results
$sorted | Format-Table -Property @(
    @{ Label = "#"; Expression = { $_."#" }; Width = 5 },
    @{ Label = "Lineas"; Expression = { "{0:N0}" -f $_.Lineas }; Width = 10; Alignment = "Right" },
    @{ Label = "Archivo"; Expression = { $_.Archivo }; Width = 38 },
    @{ Label = "Ruta Relativa"; Expression = { $_.Ruta } }
) -AutoSize

Write-Host "------------------------------------------------------------------" -ForegroundColor Cyan
Write-Host (" Total Archivos escaneados : {0:N0}" -f $files.Count) -ForegroundColor Green
Write-Host (" Archivos mostrados        : {0:N0}" -f $sorted.Count) -ForegroundColor Green
Write-Host (" Total Líneas de Código    : {0:N0}" -f $totalLinesOverall) -ForegroundColor Yellow
Write-Host "------------------------------------------------------------------" -ForegroundColor Cyan

# CSV Export if requested
if (![string]::IsNullOrWhiteSpace($CsvExportPath)) {
    $sorted | Select-Object "#", "Lineas", "Archivo", "Ruta", "RutaCompleta" |
        Export-Csv -Path $CsvExportPath -NoTypeInformation -Encoding UTF8
    Write-Host " Reporte exportado a CSV en: $CsvExportPath" -ForegroundColor Green
}
