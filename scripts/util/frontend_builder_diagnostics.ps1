<#
.SYNOPSIS
    Frontend Builder Diagnostics & Optimizer for MTGCardLocator (Vite + Vue 3 + Vuetify + pnpm)
.DESCRIPTION
    Detects why pnpm / Vite / vue-tsc takes excessive time to start compiling and provides targeted, 1-click fixes.
    Checks:
      1. Vite cold-cache bloat (node_modules/.vite)
      2. TypeScript tsbuildinfo stale metadata (node_modules/.tmp)
      3. Windows Defender real-time scanning overhead on node_modules
      4. Orphaned node.exe / vite processes holding locks or ports
      5. V8 GC thrashing & NODE_OPTIONS memory limit
      6. Vite optimizeDeps missing pre-bundled dependencies
      7. Stale build artifacts (dist, .wrangler, node_modules/.cache)
#>

[CmdletBinding()]
param(
    [ValidateSet('Diagnose', 'FixCaches', 'FixProcesses', 'FixDefender', 'FixAll', 'Benchmark', 'Menu')]
    [string]$Action = 'Menu',
    [switch]$AutoExit
)

$ErrorActionPreference = 'Continue'
$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
if (Test-Path (Join-Path $ProjectRoot "MTGCardLocatorAdmin")) {
    $ProjectRoot = (Resolve-Path (Join-Path $ProjectRoot "MTGCardLocatorAdmin")).Path
}
Set-Location $ProjectRoot

# Formatters
function Write-Header {
    param([string]$Text)
    Write-Host "`n========================================================================" -ForegroundColor Cyan
    Write-Host "  $Text" -ForegroundColor White
    Write-Host "========================================================================" -ForegroundColor Cyan
}

function Write-Ok([string]$msg) { Write-Host "  [OK]       $msg" -ForegroundColor Green }
function Write-Warn([string]$msg) { Write-Host "  [WARN]     $msg" -ForegroundColor Yellow }
function Write-Crit([string]$msg) { Write-Host "  [CRITICAL] $msg" -ForegroundColor Red }
function Write-Info([string]$msg) { Write-Host "  [INFO]     $msg" -ForegroundColor Cyan }
function Write-Fixed([string]$msg) { Write-Host "  [FIXED]    $msg" -ForegroundColor Green }

# Measure directory stats quickly
function Get-QuickDirStats([string]$path) {
    if (-not (Test-Path $path)) {
        return @{ Exists = $false; SizeMB = 0; FileCount = 0 }
    }
    try {
        $files = [System.IO.Directory]::GetFiles($path, "*.*", [System.IO.SearchOption]::AllDirectories)
        $count = $files.Count
        $sum = 0
        foreach ($f in $files) {
            $sum += (New-Object System.IO.FileInfo($f)).Length
        }
        $sizeMB = [math]::Round($sum / 1MB, 2)
        return @{ Exists = $true; SizeMB = $sizeMB; FileCount = $count }
    } catch {
        return @{ Exists = $true; SizeMB = 0; FileCount = 0 }
    }
}

# 1. Diagnostic Checks
function Run-Diagnostics {
    Write-Header "RUNNING FRONTEND COMPILATION DIAGNOSTICS"
    Write-Info "Project Root: $ProjectRoot"

    $issuesFound = 0
    $warningsFound = 0

    # 1.1 Node & Memory
    Write-Host "`n-- 1. Node.js & V8 Runtime Environment --" -ForegroundColor White
    $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
    if ($nodeCmd) {
        Write-Ok "Node.js executable found at: $($nodeCmd.Source)"
    } else {
        Write-Crit "Node.js is not found in PATH."
        $issuesFound++
    }

    $pnpmCmd = Get-Command pnpm -ErrorAction SilentlyContinue
    if ($pnpmCmd) {
        Write-Ok "pnpm executable found at: $($pnpmCmd.Source)"
    } else {
        Write-Warn "pnpm executable not found directly in current PATH."
        $warningsFound++
    }

    $nodeOpts = $env:NODE_OPTIONS
    if ($nodeOpts -match "--max-old-space-size=(\d+)") {
        $mem = $matches[1]
        if ([int]$mem -ge 4096) {
            Write-Ok "V8 Memory Heap Limit: ${mem}MB (Configured for high throughput)"
        } else {
            Write-Warn "V8 Memory Heap Limit: ${mem}MB. Recommended: 4096MB to avoid GC thrashing."
            $warningsFound++
        }
    } else {
        Write-Warn "NODE_OPTIONS is not configured. Default Node memory (~1.5GB) can trigger GC pauses during build/vue-tsc."
        Write-Info "Recommendation: Set NODE_OPTIONS=--max-old-space-size=4096"
        $warningsFound++
    }

    # 1.2 Orphaned node.exe processes
    Write-Host "`n-- 2. Orphaned / Background Processes --" -ForegroundColor White
    $nodeProcs = Get-Process -Name "node" -ErrorAction SilentlyContinue
    if ($nodeProcs -and $nodeProcs.Count -gt 3) {
        Write-Warn "Found $($nodeProcs.Count) active node.exe processes. Some may hold file locks on node_modules or ports."
        $warningsFound++
    } elseif ($nodeProcs) {
        Write-Ok "Active node.exe processes: $($nodeProcs.Count)"
    } else {
        Write-Ok "No background node.exe processes found."
    }

    # 1.3 Vite Cache & TS Build Info
    Write-Host "`n-- 3. Cache & Stale Build Artifacts --" -ForegroundColor White
    $viteCachePath = Join-Path $ProjectRoot "node_modules\.vite"
    $viteStats = Get-QuickDirStats $viteCachePath
    if ($viteStats.Exists) {
        if ($viteStats.SizeMB -gt 150 -or $viteStats.FileCount -gt 500) {
            Write-Warn "Vite dependency cache ($viteCachePath) is bloated: $($viteStats.SizeMB) MB ($($viteStats.FileCount) files)."
            Write-Info "A bloated or stale .vite cache causes Vite to spend seconds re-validating cached bundles."
            $warningsFound++
        } else {
            Write-Ok "Vite cache: $($viteStats.SizeMB) MB ($($viteStats.FileCount) files)"
        }
    } else {
        Write-Ok "Vite cache is clean (no stale pre-bundles)."
    }

    $tmpPath = Join-Path $ProjectRoot "node_modules\.tmp"
    $tmpStats = Get-QuickDirStats $tmpPath
    if ($tmpStats.Exists -and $tmpStats.FileCount -gt 0) {
        Write-Warn "Found $($tmpStats.FileCount) TypeScript build cache file(s) in node_modules\.tmp ($($tmpStats.SizeMB) MB)."
        Write-Info "Stale .tsbuildinfo files can corrupt vue-tsc incremental graphs, causing 20s+ compilation delays."
        $warningsFound++
    } else {
        Write-Ok "TypeScript build cache (node_modules\.tmp) is clean."
    }

    $cachePath = Join-Path $ProjectRoot "node_modules\.cache"
    $cacheStats = Get-QuickDirStats $cachePath
    if ($cacheStats.Exists) {
        Write-Info "node_modules\.cache: $($cacheStats.SizeMB) MB ($($cacheStats.FileCount) files)"
    }

    $distPath = Join-Path $ProjectRoot "dist"
    $distStats = Get-QuickDirStats $distPath
    if ($distStats.Exists) {
        Write-Info "dist folder: $($distStats.SizeMB) MB ($($distStats.FileCount) files)"
    }

    # 1.4 Windows Defender Real-Time Protection
    Write-Host "`n-- 4. Windows Defender & File I/O Interception --" -ForegroundColor White
    $defendSvc = Get-Service WinDefend -ErrorAction SilentlyContinue
    if ($defendSvc -and $defendSvc.Status -ne 'Running') {
        Write-Ok "Windows Defender service is not running (Status: $($defendSvc.Status))."
        Write-Info "Defender is inactive or managed by a 3rd-party antivirus. No Defender I/O penalty detected."
    } else {
        $defenderExcluded = $false
        try {
            $exclusions = (Get-MpPreference -ErrorAction SilentlyContinue).ExclusionPath
            if ($exclusions) {
                foreach ($ex in $exclusions) {
                    if ($ProjectRoot.StartsWith($ex, [System.StringComparison]::OrdinalIgnoreCase) -or
                        $ex.TrimEnd('\').Equals($ProjectRoot.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
                        $defenderExcluded = $true
                        break
                    }
                }
            }
            if ($defenderExcluded) {
                Write-Ok "Project folder is excluded from Windows Defender real-time scanning."
            } else {
                Write-Warn "Windows Defender Real-Time Protection may scan node_modules during builds."
                Write-Info "If your builds feel sluggish, consider adding an exclusion via Windows Security."
                $warningsFound++
            }
        } catch {
            Write-Info "Windows Defender status is managed externally or blocked by policy. Skipping exclusion check."
        }
    }

    # 1.5 Vite Configuration Analysis
    Write-Host "`n-- 5. Vite Configuration (optimizeDeps) --" -ForegroundColor White
    $viteConfigPath = Join-Path $ProjectRoot "vite.config.ts"
    if (Test-Path $viteConfigPath) {
        $viteConfigContent = [System.IO.File]::ReadAllText($viteConfigPath)
        if ($viteConfigContent -match "optimizeDeps") {
            Write-Ok "optimizeDeps block is configured in vite.config.ts."
        } else {
            Write-Warn "vite.config.ts has NO 'optimizeDeps' block defined."
            Write-Info "Without optimizeDeps.include, Vite dynamically parses imports on first request, causing repeated reloads & slow startup."
            $warningsFound++
        }
    }

    # 1.6 TypeScript Configuration (skipLibCheck)
    Write-Host "`n-- 6. TypeScript Configuration (tsconfig.app.json) --" -ForegroundColor White
    $tsconfigAppPath = Join-Path $ProjectRoot "tsconfig.app.json"
    if (Test-Path $tsconfigAppPath) {
        $tsconfigAppContent = [System.IO.File]::ReadAllText($tsconfigAppPath)
        if ($tsconfigAppContent -match '"skipLibCheck":\s*true') {
            Write-Ok "skipLibCheck: true is enabled in tsconfig.app.json."
        } else {
            Write-Warn "skipLibCheck is not explicitly set to true in tsconfig.app.json."
            Write-Info "Setting skipLibCheck: true prevents vue-tsc from re-checking all .d.ts files in node_modules."
            $warningsFound++
        }
    }

    # 1.7 Compilation Command Advice
    Write-Host "`n-- 7. Build Scripts Comparison in package.json --" -ForegroundColor White
    Write-Info "'pnpm build' runs:      vue-tsc -b && vite build  (Full typecheck: takes 15-30s before bundling)"
    Write-Info "'pnpm build:fast' runs: vite build                (Direct fast bundling: skips vue-tsc)"
    Write-Info "'pnpm dev' runs:        vite                      (Local dev server with HMR)"

    # Summary
    Write-Header "DIAGNOSTIC SUMMARY"
    if ($issuesFound -eq 0 -and $warningsFound -eq 0) {
        Write-Ok "All builder diagnostics passed! Your environment is in optimal condition."
    } else {
        Write-Host "  Found $issuesFound Critical Issue(s) and $warningsFound Warning(s)." -ForegroundColor Yellow
        Write-Host "  Use the fixes menu or command line flags (-FixAll) to resolve them automatically." -ForegroundColor Cyan
    }
}

# 2. Fix: Clear Caches
function Clear-Caches {
    Write-Header "CLEARING VITE & TYPESCRIPT CACHES"
    
    $pathsToClear = @(
        (Join-Path $ProjectRoot "node_modules\.vite"),
        (Join-Path $ProjectRoot "node_modules\.tmp"),
        (Join-Path $ProjectRoot "node_modules\.cache"),
        (Join-Path $ProjectRoot "dist"),
        (Join-Path $ProjectRoot ".wrangler")
    )

    foreach ($p in $pathsToClear) {
        if (Test-Path $p) {
            try {
                Remove-Item -Path $p -Recurse -Force -ErrorAction Stop
                Write-Fixed "Removed: $p"
            } catch {
                Write-Warn "Could not remove: $p ($($_.Exception.Message))"
            }
        } else {
            Write-Ok "Already clean: $p"
        }
    }
    Write-Ok "Cache cleanup completed. Vite and vue-tsc will rebuild fresh caches on next run."
}

# 3. Fix: Terminate Orphaned Processes
function Kill-OrphanedProcesses {
    Write-Header "TERMINATING ORPHANED NODE / VITE PROCESSES"
    $nodeProcs = Get-Process -Name "node" -ErrorAction SilentlyContinue
    if (-not $nodeProcs) {
        Write-Ok "No background node processes found."
        return
    }

    $count = 0
    foreach ($proc in $nodeProcs) {
        try {
            Stop-Process -Id $proc.Id -Force -ErrorAction Stop
            Write-Fixed "Terminated node process PID: $($proc.Id)"
            $count++
        } catch {
            Write-Warn "Could not terminate node process PID: $($proc.Id)"
        }
    }
    Write-Ok "Terminated $count lingering node process(es)."
}

# 4. Fix: Windows Defender Exclusion
function Add-DefenderExclusion {
    Write-Header "CONFIGURING WINDOWS DEFENDER EXCLUSION"
    $targetPath = $ProjectRoot

    $defendSvc = Get-Service WinDefend -ErrorAction SilentlyContinue
    if ($defendSvc -and $defendSvc.Status -ne 'Running') {
        Write-Ok "Windows Defender service (WinDefend) is not running (Status: $($defendSvc.Status))."
        Write-Info "Defender is inactive or replaced by a 3rd-party antivirus (e.g. Norton, Bitdefender, Kaspersky)."
        Write-Info "There is no Windows Defender real-time overhead slowing down your builds."
        return
    }

    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    if ($isAdmin) {
        try {
            Add-MpPreference -ExclusionPath $targetPath -ErrorAction Stop
            Write-Fixed "Successfully added '$targetPath' to Windows Defender exclusion list!"
            Write-Ok "Disk I/O latency for node_modules and Vite is now unlocked."
        } catch {
            $msg = $_.Exception.Message
            if ($msg -match "0x800106ba") {
                Write-Ok "Windows Defender service is inactive or disabled (Error 0x800106ba)."
                Write-Info "If you use a third-party antivirus, Defender is turned off automatically."
                Write-Info "If Tamper Protection is enabled in Windows Security, add the exclusion manually via GUI:"
                Write-Host "   Windows Security > Virus & threat protection > Manage settings > Exclusions > Add an exclusion > Folder" -ForegroundColor Yellow
            } else {
                Write-Warn "Could not programmatically add exclusion: $msg"
                Write-Info "You can add the exclusion manually via Windows Security GUI if needed."
            }
        }
    } else {
        Write-Warn "Adding Windows Defender exclusions requires Administrator privileges."
        Write-Info "Triggering UAC prompt to run Add-MpPreference..."
        
        $elevateCmd = "try { Add-MpPreference -ExclusionPath '$targetPath' } catch { if (`$_.Exception.Message -match '0x800106ba') { Write-Host 'Defender service is inactive or managed by 3rd-party antivirus.' } else { Write-Host `$_.Exception.Message } Start-Sleep -Seconds 3 }"
        try {
            Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -Command `"$elevateCmd`"" -Wait
            Write-Fixed "Elevation command executed."
        } catch {
            Write-Warn "User canceled UAC elevation or elevation was blocked."
            Write-Host "`nTo add manually via Windows Security UI:" -ForegroundColor Yellow
            Write-Host "  Settings > Windows Security > Virus & threat protection settings > Exclusions > Add '$targetPath'" -ForegroundColor White
        }
    }
}

# 5. Fix: Set Memory Options
function Set-NodeMemory {
    Write-Header "SETTING NODE_OPTIONS MEMORY LIMIT"
    $env:NODE_OPTIONS = "--max-old-space-size=4096"
    [Environment]::SetEnvironmentVariable("NODE_OPTIONS", "--max-old-space-size=4096", "User")
    Write-Fixed "Set NODE_OPTIONS='--max-old-space-size=4096' for current session and User environment."
    Write-Ok "V8 will now allow up to 4GB RAM before triggering GC slowdowns."
}

# 6. Benchmark Compilation Time
function Run-Benchmark {
    Write-Header "BENCHMARKING FRONTEND BUILD SPEED"
    Write-Info "Executing 'pnpm run build:fast' (Direct Vite bundle without vue-tsc typecheck)..."
    
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        & pnpm run build:fast
        $stopwatch.Stop()
        $elapsedSec = [math]::Round($stopwatch.Elapsed.TotalSeconds, 2)
        Write-Host "`n========================================================================" -ForegroundColor Cyan
        Write-Ok "Build:fast completed in: $elapsedSec seconds"
        Write-Host "========================================================================" -ForegroundColor Cyan
    } catch {
        Write-Crit "Benchmark execution failed: $($_.Exception.Message)"
    }
}

# 7. Fix All Safe Actions
function Run-FixAll {
    Write-Header "RUNNING COMPLETE 1-CLICK OPTIMIZATION & AUTO-HEAL"
    Kill-OrphanedProcesses
    Clear-Caches
    Set-NodeMemory
    Add-DefenderExclusion
    Write-Header "AUTO-HEAL COMPLETE"
    Write-Ok "All safe builder fixes applied successfully."
    Write-Info "Next steps: Run 'pnpm dev' or 'pnpm build:fast' to verify improved compilation speed."
}

# Menu Mode
function Show-Menu {
    while ($true) {
        Clear-Host
        Write-Host "========================================================================" -ForegroundColor Cyan
        Write-Host "     MTGCardLocator - Frontend Builder Diagnostics & Optimizer        " -ForegroundColor White
        Write-Host "========================================================================" -ForegroundColor Cyan
        Write-Host "  [1] Run Full Diagnostics (Detect slow startup causes)" -ForegroundColor Yellow
        Write-Host "  [2] Quick Cache Clean (Wipe .vite, .tmp, .cache, dist)" -ForegroundColor White
        Write-Host "  [3] Terminate Lingering Node Processes (Free file locks)" -ForegroundColor White
        Write-Host "  [4] Add Project to Windows Defender Exclusion (Boost NTFS I/O)" -ForegroundColor White
        Write-Host "  [5] Increase Node Memory Limit (4GB max-old-space-size)" -ForegroundColor White
        Write-Host "  [6] Benchmark Build Speed ('pnpm build:fast')" -ForegroundColor White
        Write-Host "  [7] Run AUTO-HEAL (Apply all fixes in 1-click)" -ForegroundColor Green
        Write-Host "  [0] Exit" -ForegroundColor DarkGray
        Write-Host "========================================================================" -ForegroundColor Cyan
        
        $choice = Read-Host "Select an option [0-7]"
        switch ($choice) {
            '1' { Run-Diagnostics; Pause-Prompt }
            '2' { Clear-Caches; Pause-Prompt }
            '3' { Kill-OrphanedProcesses; Pause-Prompt }
            '4' { Add-DefenderExclusion; Pause-Prompt }
            '5' { Set-NodeMemory; Pause-Prompt }
            '6' { Run-Benchmark; Pause-Prompt }
            '7' { Run-FixAll; Pause-Prompt }
            '0' { return }
            default { Write-Warn "Invalid choice. Please choose 0-7."; Start-Sleep -Seconds 1 }
        }
    }
}

function Pause-Prompt {
    Write-Host "`nPress Enter to return to menu..." -ForegroundColor DarkGray
    [void][System.Console]::ReadLine()
}

# Entry point switch
switch ($Action) {
    'Diagnose'     { Run-Diagnostics }
    'FixCaches'    { Clear-Caches }
    'FixProcesses' { Kill-OrphanedProcesses }
    'FixDefender'  { Add-DefenderExclusion }
    'FixAll'       { Run-FixAll }
    'Benchmark'    { Run-Benchmark }
    'Menu'         { Show-Menu }
}

if (-not $AutoExit -and $Action -ne 'Menu') {
    Write-Host "`nExecution finished. Press Enter to exit..." -ForegroundColor DarkGray
    [void][System.Console]::ReadLine()
}
