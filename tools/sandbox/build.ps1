# Builds sandbox_run.exe with the C# compiler that ships with Windows (.NET Framework 4.x). No downloads.
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$out = Join-Path $PSScriptRoot '..\..\runtime\sandbox_run.exe'
New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
& $csc /nologo /optimize+ /platform:x64 /target:exe "/out:$out" (Join-Path $PSScriptRoot 'sandbox_run.cs')
if ($LASTEXITCODE -ne 0) { throw "csc failed" }
Write-Output "built $out"
