<#
.SYNOPSIS
  Headless validation for Frag to Fame: import project, then run every suite in tests/run_tests.gd.
.DESCRIPTION
  Suites run side by side, one Godot process each (-Jobs at a time), every process with its own
  user:// folder so they cannot touch each other's files or the owner's saves and settings.
  Godot is located in this order:
    1. -Godot <path>
    2. $env:GODOT_BIN
    3. godot / godot4 / Godot_v4.7.2-stable_*_console on PATH
    4. Known local installs, then a shallow search of C:\GrevCo and common install folders
       for Godot_v4.7.2-stable*_console.exe
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\validate.ps1
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\validate.ps1 -Godot "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"
#>
param(
    [string]$Godot = $env:GODOT_BIN,
    [int]$Jobs = [Math]::Max(1, [Math]::Min(12, [Math]::Floor([Environment]::ProcessorCount * 0.6))),
    [int]$SuiteTimeoutSeconds = 600
)

$project = Split-Path -Parent $PSScriptRoot
$requiredVersion = '4.7.2.stable'

function Find-Godot {
    foreach ($name in @('godot', 'godot4', 'Godot_v4.7.2-stable_win64_console', 'Godot_v4.7.2-stable_mono_win64_console')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }

    $known = @(
        'C:\GrevCo\Tools\Godot\Godot_v4.7.2-stable_mono_win64_console.exe',
        'C:\GrevCo\PokeArkova\Tools\Godot\Editor\Godot_v4.7.2-stable_mono_win64_console.exe'
    )
    foreach ($path in $known) {
        if (Test-Path $path) { return $path }
    }

    $roots = @('C:\GrevCo', "$env:LOCALAPPDATA\Programs", "$env:ProgramFiles", "$env:USERPROFILE\Downloads",
               "$env:USERPROFILE\Desktop", 'C:\Godot', 'C:\Tools')
    foreach ($root in $roots) {
        if (-not $root -or -not (Test-Path $root)) { continue }
        $hit = Get-ChildItem -Path $root -Filter 'Godot_v4.7.2-stable*_console.exe' -Recurse -Depth 5 `
                   -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

if (-not $Godot) {
    $Godot = Find-Godot
}
if (-not $Godot) {
    Write-Host "Could not find Godot 4.7.2." -ForegroundColor Red
    Write-Host "Pass -Godot <path> or set GODOT_BIN to the *_console.exe build, e.g.:" -ForegroundColor Red
    Write-Host '  $env:GODOT_BIN = "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"' -ForegroundColor Yellow
    exit 2
}
if (-not (Test-Path $Godot)) {
    Write-Host "Godot executable not found: $Godot" -ForegroundColor Red
    exit 2
}

Write-Host "== Godot: $Godot ==" -ForegroundColor Cyan
$version = (& $Godot --version | Out-String).Trim()
Write-Host $version
if ($version -notlike "$requiredVersion*") {
    Write-Host "WARNING: expected Godot $requiredVersion, found '$version'." -ForegroundColor Yellow
}

Write-Host "== Headless import (parses all scripts and scenes) ==" -ForegroundColor Cyan
# Native stderr is merged into the log; don't let PowerShell treat it as a terminating error.
$importLog = & $Godot --headless --path $project --import 2>&1 | ForEach-Object { "$_" } | Out-String
Write-Host $importLog
$importErrors = ($importLog -split "`n") | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|ERROR:|Failed to load' }
if ($importErrors) {
    Write-Host "Import reported errors:" -ForegroundColor Red
    $importErrors | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    exit 1
}

Write-Host "== Headless tests ($Jobs at a time) ==" -ForegroundColor Cyan
# The longest suites start first, so none of them is left running alone at the end.
$longest = @('world_simulation_suite.gd', 'calendar_run_suite.gd', 'competitions_suite.gd', 'official_map_suite.gd',
    'movement_suite.gd', 'bot_utility_suite.gd',
    'map_creator_suite.gd', 'world_cups_suite.gd', 'manager_career_suite.gd', 'world_seasons_suite.gd', 'career_competitions_suite.gd',
    'map_editor_suite.gd', 'ai_suite.gd')
$suites = @(Select-String -Path (Join-Path $project 'tests\run_tests.gd') -Pattern '^\t"res://tests/suites/(\w+\.gd)"' |
    ForEach-Object { $_.Matches[0].Groups[1].Value })
$queue = New-Object System.Collections.Queue
@($longest | Where-Object { $suites -contains $_ }) + @($suites | Where-Object { $longest -notcontains $_ }) |
    ForEach-Object { $queue.Enqueue($_) }
$suiteCount = $queue.Count
# Painted map surfaces are the one thing suites share: they are keyed by the painter's code.
$surfaces = Join-Path ([IO.Path]::GetTempPath()) 'f2f_validate_surfaces'
New-Item -ItemType Directory -Force $surfaces | Out-Null
$work = Join-Path ([IO.Path]::GetTempPath()) "f2f_validate_$PID"
New-Item -ItemType Directory -Force $work | Out-Null
$watch = [Diagnostics.Stopwatch]::StartNew()
$running = @()
$passed = 0
$failedChecks = 0
$badSuites = @()
$appData = $env:APPDATA
try {
    while ($queue.Count -gt 0 -or $running.Count -gt 0) {
        while ($queue.Count -gt 0 -and $running.Count -lt $Jobs) {
            $suite = $queue.Dequeue()
            $home_ = Join-Path $work $suite
            $cache = Join-Path $home_ 'Godot\app_userdata\Frag to Fame\cache'
            New-Item -ItemType Directory -Force $cache | Out-Null
            New-Item -ItemType Junction -Path "$cache\surfaces" -Target $surfaces | Out-Null
            $env:APPDATA = $home_
            $process = Start-Process $Godot -PassThru -NoNewWindow `
                -ArgumentList '--headless', '--path', "`"$project`"", '--script', 'res://tests/run_tests.gd', '--', "--suite=$suite" `
                -RedirectStandardOutput "$home_\out.txt" -RedirectStandardError "$home_\err.txt"
            $env:APPDATA = $appData
            $null = $process.Handle
            $running += [pscustomobject]@{ Suite = $suite; Process = $process; Home = $home_; Started = Get-Date }
        }
        Start-Sleep -Milliseconds 100
        $still = @()
        foreach ($job in $running) {
            $seconds = ((Get-Date) - $job.Started).TotalSeconds
            $timedOut = $false
            if (-not $job.Process.HasExited) {
                if ($seconds -lt $SuiteTimeoutSeconds) { $still += $job; continue }
                $timedOut = $true
                & taskkill /T /F /PID $job.Process.Id | Out-Null
            }
            $job.Process.WaitForExit()
            $log = [string](Get-Content "$($job.Home)\out.txt" -Raw -Encoding UTF8) + [string](Get-Content "$($job.Home)\err.txt" -Raw -Encoding UTF8)
            $total = [regex]::Match($log, '== (\d+) passed, (\d+) failed ==')
            # A GDScript runtime error aborts the current test function without failing a check, so any
            # SCRIPT ERROR in the log fails validation (expected errors from tests use push_error instead).
            $ok = -not $timedOut -and $job.Process.ExitCode -eq 0 -and $total.Success -and
                [int]$total.Groups[1].Value -gt 0 -and $log -notmatch 'SCRIPT ERROR'
            if ($total.Success) {
                $passed += [int]$total.Groups[1].Value
                $failedChecks += [int]$total.Groups[2].Value
            }
            if ($ok) {
                Write-Host ('  ok    {0,-36} {1,5} checks {2,6:n1} s' -f $job.Suite, $total.Groups[1].Value, $seconds)
            } else {
                $badSuites += $job.Suite
                Write-Host $log
                Write-Host ('  FAIL  {0}{1}' -f $job.Suite, $(if ($timedOut) { ' (timed out)' } else { " (exit $($job.Process.ExitCode))" })) -ForegroundColor Red
            }
        }
        $running = $still
    }
}
finally {
    $env:APPDATA = $appData
    foreach ($job in $running) { & taskkill /T /F /PID $job.Process.Id 2>$null | Out-Null }
    # Unlink the shared folder first, so clearing up cannot reach through it.
    Get-ChildItem $work -Directory | ForEach-Object {
        $link = Join-Path $_.FullName 'Godot\app_userdata\Frag to Fame\cache\surfaces'
        if (Test-Path $link) { [IO.Directory]::Delete($link) }
    }
    # The \\?\ form reaches test saves whose paths are over 260 characters; Remove-Item leaves them behind.
    try { [IO.Directory]::Delete("\\?\$work", $true) }
    catch { Write-Host "Could not clear up ${work}: $_" -ForegroundColor Yellow }
}
Write-Host ('== {0} suites: {1} passed, {2} failed in {3:n0} s ==' -f $suiteCount, $passed, $failedChecks, $watch.Elapsed.TotalSeconds)
if ($badSuites.Count -gt 0 -or $suiteCount -eq 0) {
    Write-Host "Tests FAILED: $($badSuites -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "All validation steps passed." -ForegroundColor Green
exit 0
