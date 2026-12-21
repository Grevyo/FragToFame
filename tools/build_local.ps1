<#
.SYNOPSIS
  Refreshes the playable Windows build in builds\Windows. Run after every push to main.
.DESCRIPTION
  Exports the release build beside the current one, starts it headless to see that it boots, then
  swaps it in. When any step fails the previous build stays as it was. BUILD.txt names the commit.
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

$builds = Join-Path $project 'builds'
$target = Join-Path $builds 'Windows'
$staging = Join-Path $builds 'Windows-next'
New-Item -ItemType Directory -Force $staging, $target | Out-Null
foreach ($folder in @($staging, $target)) {
    $ignore = Join-Path $folder '.gdignore'
    if (-not (Test-Path $ignore)) { New-Item -ItemType File $ignore | Out-Null }
}

Write-Host '== Export ==' -ForegroundColor Cyan
$exe = Join-Path $staging 'FragToFame.exe'
$pck = Join-Path $staging 'FragToFame.pck'
$started = Get-Date
$log = & $Godot --headless --path $project --export-release $preset $exe 2>&1 | ForEach-Object { "$_" } | Out-String
$exportExit = $LASTEXITCODE
$fresh = (Test-Path $exe) -and (Test-Path $pck) -and ((Get-Item $pck).LastWriteTime -ge $started)
if ($exportExit -ne 0 -or -not $fresh) {
    Write-Host $log
    Write-Host "Export failed (exit $exportExit); the previous build is unchanged." -ForegroundColor Red
    exit 1
}

Write-Host '== Start check ==' -ForegroundColor Cyan
$out = Join-Path $staging 'start.log'
$err = Join-Path $staging 'start-errors.log'
$run = Start-Process $exe -ArgumentList '--headless', '--quit-after', '120' -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $out -RedirectStandardError $err
$null = $run.Handle
if (-not $run.WaitForExit(60000)) {
    $run.Kill()
    Write-Host 'The build did not start and quit within a minute; the previous build is unchanged.' -ForegroundColor Red
    exit 1
}
$problems = Get-Content $out, $err | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Failed to load|Cannot open file' }
if ($run.ExitCode -ne 0 -or $problems) {
    $problems | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    Write-Host "The build does not start cleanly (exit $($run.ExitCode)); the previous build is unchanged." -ForegroundColor Red
    exit 1
}
Remove-Item $out, $err

$commit = (& git -C $project log -1 --format='%h %s' | Out-String).Trim()
$dirty = (& git -C $project status --porcelain --untracked-files=no | Out-String).Trim()
if ($dirty) { $commit += ' (plus uncommitted changes)' }
"Frag to Fame, local build`r`nCommit: $commit`r`nBuilt:  $(Get-Date -Format 'yyyy-MM-dd HH:mm')" |
    Set-Content (Join-Path $staging 'BUILD.txt') -Encoding utf8
Copy-Item (Join-Path $project 'CREDITS.md') $staging -Force

try {
    # A running game holds its .exe open: find out before anything is replaced.
    $current = Join-Path $target 'FragToFame.exe'
    if (Test-Path $current) { [IO.File]::Open($current, 'Open', 'ReadWrite', 'None').Close() }
    Copy-Item (Join-Path $staging '*') $target -Recurse -Force -ErrorAction Stop
} catch {
    Write-Host "Could not replace the build (is the game running?). The new one is in $staging" -ForegroundColor Yellow
    exit 1
}
Write-Host "Ready: $(Join-Path $target 'FragToFame.exe')  [$commit]" -ForegroundColor Green
exit 0
