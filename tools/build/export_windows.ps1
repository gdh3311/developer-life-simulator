# Builds the Windows release into build/windows/:
#   DeveloperLifeSimulator.exe (pck embedded), runtime/ (sandbox helper, Node, MinGit), licences.
# Usage: powershell -ExecutionPolicy Bypass -File tools/build/export_windows.ps1 -Godot <godot console exe> [-Build <n>]
# Needs the Godot 4.7.2 export templates (tools/build/fetch_templates.ps1) and runtime/ (tools/runtime/fetch.ps1).
param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [int]$Build = 0
)
$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$out = Join-Path $root 'build\windows'
$templates = Join-Path $root 'build\templates'
$release = Join-Path $templates 'windows_release_x86_64.exe'
if (-not (Test-Path $release)) { throw "export template missing: $release (run tools/build/fetch_templates.ps1)" }
foreach ($need in 'runtime\sandbox_run.exe', 'runtime\node\node.exe', 'runtime\git\cmd\git.exe') {
    if (-not (Test-Path (Join-Path $root $need))) { throw "missing $need (run tools/runtime/fetch.ps1 / tools/sandbox/build.ps1)" }
}

# Build number: given, or the commit count. Written into the pck as res://build.json.
$commit = (& git -C $root rev-parse --short HEAD).Trim()
if ($Build -le 0) { $Build = [int](& git -C $root rev-list --count HEAD).Trim() }
$dirty = [bool](& git -C $root status --porcelain --untracked-files=no)
$info = [ordered]@{ build = "$Build"; commit = $commit + $(if ($dirty) { '+' } else { '' }); date = (Get-Date -Format 'yyyy-MM-dd') }
$buildJson = Join-Path $root 'build.json'
[IO.File]::WriteAllText($buildJson, ($info | ConvertTo-Json), [Text.UTF8Encoding]::new($false))

# The preset points at our template copy (kept out of %APPDATA%).
$presets = Join-Path $root 'export_presets.cfg'
$original = [IO.File]::ReadAllText($presets)
$withTemplate = $original.Replace('custom_template/release=""', 'custom_template/release="' + $release.Replace('\', '/') + '"')
[IO.File]::WriteAllText($presets, $withTemplate, [Text.UTF8Encoding]::new($false))
try {
    if (Test-Path $out) { Remove-Item -Recurse -Force $out }
    New-Item -ItemType Directory -Path $out | Out-Null
    & $Godot --headless --path $root --export-release 'Windows' (Join-Path $out 'DeveloperLifeSimulator.exe') 2>&1 | Tee-Object -Variable log | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path (Join-Path $out 'DeveloperLifeSimulator.exe'))) {
        $log | Select-Object -Last 30 | Write-Host
        throw 'export failed'
    }
} finally {
    [IO.File]::WriteAllText($presets, $original, [Text.UTF8Encoding]::new($false))
    Remove-Item -Force $buildJson -ErrorAction SilentlyContinue
}

# Runtime next to the executable (Runtime.runtime_dir() in an exported build).
$rt = Join-Path $out 'runtime'
New-Item -ItemType Directory -Path $rt | Out-Null
Copy-Item (Join-Path $root 'runtime\sandbox_run.exe') $rt
Copy-Item -Recurse (Join-Path $root 'runtime\node') $rt
Copy-Item -Recurse (Join-Path $root 'runtime\git') $rt
Copy-Item (Join-Path $root 'docs\THIRD_PARTY_NOTICES.md') $out

$size = (Get-ChildItem -Recurse $out | Measure-Object -Sum Length).Sum / 1MB
Write-Host ("built {0} (build {1}, {2}) - {3:N0} MB" -f $out, $Build, $info.commit, $size)
