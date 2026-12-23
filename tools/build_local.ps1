<#
.SYNOPSIS
  Refreshes the playable Windows build in builds\Windows. Run after every push to main.
.DESCRIPTION
  Exports the release build straight over the one in builds\Windows, then starts it headless to see
  that it boots. It creates no other files or folders. Close the game first.
  Needs the Godot 4.7.2 export templates. The build is for the owner's own machine: it contains the
  ithappy characters, which have no redistribution licence, so never upload it.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\build_local.ps1
#>
param(
    [string]$Godot = $env:GODOT_BIN
)

$project = Split-Path -Parent $PSScriptRoot
if (-not $Godot) { $Godot = 'C:\GrevCo\Tools\Godot\Godot_v4.7.2-stable_mono_win64_console.exe' }
if (-not (Test-Path $Godot)) {
    Write-Host "Godot not found: $Godot (pass -Godot <path> or set GODOT_BIN)" -ForegroundColor Red
    exit 2
}
$preset = 'Windows Local'
$presets = Join-Path $project 'export_presets.cfg'
if (-not (Test-Path $presets) -or -not (Select-String -Path $presets -SimpleMatch "name=`"$preset`"" -Quiet)) {
    Write-Host "export_presets.cfg has no '$preset' preset; add a Windows Desktop one in Godot (Project > Export)." -ForegroundColor Red
    exit 2
}

# The owner tests on this build: "playtest" lets them have their own career matches simulated.
if (-not (Select-String -Path $presets -Pattern '^custom_features="[^"]*playtest' -Quiet)) {
    Write-Host "The '$preset' preset needs the custom feature 'playtest' (Project > Export > Features)." -ForegroundColor Red
    exit 2
}

$target = Join-Path $project 'builds\Windows'
$exe = Join-Path $target 'FragToFame.exe'
$pck = Join-Path $target 'FragToFame.pck'
New-Item -ItemType Directory -Force $target | Out-Null
if (Test-Path $exe) {
    # A running game holds its .exe open: find out before anything is overwritten.
    try { [IO.File]::Open($exe, 'Open', 'ReadWrite', 'None').Close() }
    catch {
        Write-Host 'The game is running; close it and run this again.' -ForegroundColor Yellow
        exit 1
    }
}

Write-Host '== Export ==' -ForegroundColor Cyan
$started = Get-Date
$log = & $Godot --headless --path $project --export-release $preset $exe 2>&1 | ForEach-Object { "$_" } | Out-String
$exportExit = $LASTEXITCODE
$fresh = (Test-Path $exe) -and (Test-Path $pck) -and ((Get-Item $pck).LastWriteTime -ge $started)
if ($exportExit -ne 0 -or -not $fresh) {
    Write-Host $log
    Write-Host "Export failed (exit $exportExit)." -ForegroundColor Red
    exit 1
}

Write-Host '== Start check ==' -ForegroundColor Cyan
$out = [IO.Path]::GetTempFileName()
$err = [IO.Path]::GetTempFileName()
$run = Start-Process $exe -ArgumentList '--headless', '--quit-after', '120' -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $out -RedirectStandardError $err
$null = $run.Handle
if (-not $run.WaitForExit(60000)) {
    $run.Kill()
    $run.WaitForExit()
    Remove-Item $out, $err
    Write-Host 'The build did not start and quit within a minute.' -ForegroundColor Red
    exit 1
}
$problems = Get-Content $out, $err | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Failed to load|Cannot open file' }
Remove-Item $out, $err
if ($run.ExitCode -ne 0 -or $problems) {
    $problems | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    Write-Host "The build does not start cleanly (exit $($run.ExitCode))." -ForegroundColor Red
    exit 1
}

Copy-Item (Join-Path $project 'CREDITS.md') $target -Force
$commit = (& git -C $project log -1 --format='%h %s' | Out-String).Trim()
Write-Host "Ready: $exe  [$commit]" -ForegroundColor Green
exit 0
