# Downloads the Node.js and MinGit builds the game bundles into runtime/ and checks them against
# pinned SHA-256 values. The archives are not kept in the repository (about 220 MB unpacked).
# Usage: powershell -ExecutionPolicy Bypass -File tools/runtime/fetch.ps1 [-Force]
# Keep the versions in step with NODE_VERSION / GIT_VERSION in scripts/services/runtime.gd.
param([switch]$Force)
$ErrorActionPreference = 'Stop'

$nodeVersion = '26.15.0'
$nodeSha256 = '879421a4c4fc4c77a55c8e12ac1e1dadb3c4d4a52292d89d86a853468ba97f53'
$gitTag = 'v2.56.1.windows.2'
$gitFile = 'MinGit-2.56.1.2-64-bit.zip'
$gitSha256 = 'e9a9cad9be796c049d2bf709aadb728d85615011675b8e0c67548bda66f30d28'

$runtime = Join-Path $PSScriptRoot '..\..\runtime' | Resolve-Path
$staging = Join-Path ([IO.Path]::GetTempPath()) ('dls-runtime-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $staging | Out-Null

function Get-Verified([string]$url, [string]$sha256) {
    $file = Join-Path $staging ([IO.Path]::GetFileName($url))
    Write-Host "downloading $url"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    (New-Object Net.WebClient).DownloadFile($url, $file)
    $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash.ToLowerInvariant()
    if ($actual -ne $sha256) { throw "checksum mismatch for ${url}: $actual" }
    return $file
}

try {
    $nodeDir = Join-Path $runtime 'node'
    if ($Force -or -not (Test-Path (Join-Path $nodeDir 'node.exe'))) {
        $zip = Get-Verified "https://nodejs.org/dist/v$nodeVersion/node-v$nodeVersion-win-x64.zip" $nodeSha256
        Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $staging 'node')
        $unpacked = Join-Path $staging "node\node-v$nodeVersion-win-x64"
        if (Test-Path $nodeDir) { Remove-Item -Recurse -Force $nodeDir }
        New-Item -ItemType Directory -Path $nodeDir | Out-Null
        # Only the runtime and its licence: the game never runs npm.
        Copy-Item (Join-Path $unpacked 'node.exe'), (Join-Path $unpacked 'LICENSE') $nodeDir
    }
    $gitDir = Join-Path $runtime 'git'
    if ($Force -or -not (Test-Path (Join-Path $gitDir 'cmd\git.exe'))) {
        $zip = Get-Verified "https://github.com/git-for-windows/git/releases/download/$gitTag/$gitFile" $gitSha256
        if (Test-Path $gitDir) { Remove-Item -Recurse -Force $gitDir }
        Expand-Archive -LiteralPath $zip -DestinationPath $gitDir
    }
    & (Join-Path $runtime 'node\node.exe') --version
    & (Join-Path $runtime 'git\cmd\git.exe') --version
} finally {
    Remove-Item -Recurse -Force $staging -ErrorAction SilentlyContinue
}
