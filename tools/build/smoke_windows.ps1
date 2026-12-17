# Runs the exported build's self-check (--smoke) with APPDATA pointed at an empty folder, so real
# saves are untouched. Usage: powershell -ExecutionPolicy Bypass -File tools/build/smoke_windows.ps1 [-Exe <path>] [-DataDir <dir>]
param(
    [string]$Exe = (Join-Path $PSScriptRoot '..\..\build\windows\DeveloperLifeSimulator.exe'),
    [string]$DataDir = (Join-Path ([IO.Path]::GetTempPath()) ('dls-smoke-' + [Guid]::NewGuid().ToString('N')))
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Path $DataDir -Force | Out-Null
$previous = $env:APPDATA
$env:APPDATA = $DataDir
$stdout = Join-Path $DataDir 'smoke.out.txt'
try {
    # The game is a GUI-subsystem exe: & would return at once, so wait for it explicitly.
    $p = Start-Process -FilePath $Exe -ArgumentList '--headless', '--', '--smoke' -Wait -PassThru -NoNewWindow `
        -RedirectStandardOutput $stdout -RedirectStandardError (Join-Path $DataDir 'smoke.err.txt')
    $code = $p.ExitCode
} finally { $env:APPDATA = $previous }
Get-Content $stdout, (Join-Path $DataDir 'smoke.err.txt') | Where-Object { "$_" -match '^SMOKE|ERROR' } | ForEach-Object { Write-Host $_ }
Write-Host "data folder: $DataDir"
if ($code -ne 0) { throw "smoke check failed (exit $code)" }
