# Downloads the Godot 4.7.2 export templates, checks them against the official SHA512-SUMS.txt and
# keeps only the Windows x86_64 release template in build/templates/ (about 1.3 GB downloaded, ~90 MB kept).
# Usage: powershell -ExecutionPolicy Bypass -File tools/build/fetch_templates.ps1
$ErrorActionPreference = 'Stop'
$version = '4.7.2-stable'
$base = "https://github.com/godotengine/godot/releases/download/$version"
$file = "Godot_v${version}_export_templates.tpz"
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$dest = Join-Path $root 'build\templates'
$staging = Join-Path ([IO.Path]::GetTempPath()) ('dls-templates-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $staging, $dest -Force | Out-Null
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $web = New-Object Net.WebClient
    $sums = Join-Path $staging 'SHA512-SUMS.txt'
    $web.DownloadFile("$base/SHA512-SUMS.txt", $sums)
    $expected = ((Get-Content $sums | Where-Object { $_ -match [regex]::Escape($file) + '$' }) -split '\s+')[0]
    if (-not $expected) { throw "no checksum for $file" }
    $tpz = Join-Path $staging $file
    Write-Host "downloading $file"
    $web.DownloadFile("$base/$file", $tpz)
    $actual = (Get-FileHash -Algorithm SHA512 -LiteralPath $tpz).Hash.ToLowerInvariant()
    if ($actual -ne $expected.ToLowerInvariant()) { throw "checksum mismatch: $actual" }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($tpz)
    try {
        foreach ($name in 'templates/windows_release_x86_64.exe', 'templates/version.txt') {
            $entry = $zip.GetEntry($name)
            if ($null -eq $entry) { throw "$name not in $file" }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $dest ([IO.Path]::GetFileName($name))), $true)
        }
    } finally { $zip.Dispose() }
    Write-Host ("templates ready in $dest (" + (Get-Content (Join-Path $dest 'version.txt')) + ")")
} finally {
    Remove-Item -Recurse -Force $staging -ErrorAction SilentlyContinue
}
