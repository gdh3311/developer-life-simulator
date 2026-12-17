param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [switch]$Screenshots,
    [switch]$EngineVerbose,
    [ValidateSet('gameplay', 'sandbox', 'chapter', 'chapter2', 'chapter3', 'recovery', 'desk', 'browser', 'events', 'arcade', 'desk_assets', 'studio', 'career', 'chapter4', 'chapter4_edge', 'chapter5', 'chapter6', 'tickets', 'evidence', 'npc_pr', 'delegation', 'art', 'epilogue', 'chapter7', 'chapter8', 'chapter9', 'chapter10', 'chapter11', 'chapter12', 'slots')][string]$Suite = 'gameplay',
    [ValidateSet('prevent', 'recover', 'resume')][string]$Profile = 'prevent'
)

$ErrorActionPreference = 'Stop'
$workspacePath = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$enginePath = (Resolve-Path -LiteralPath $Godot).Path
$qaName = 'codien-gameplay-qa-' + [guid]::NewGuid().ToString('N')
$qaPath = Join-Path ([IO.Path]::GetTempPath()) $qaName
$outputPath = Join-Path $workspacePath 'build\gameplay-qa'
if ($Suite -eq 'chapter') { $outputPath = Join-Path $workspacePath ('build\chapter-qa\' + $Profile) }
if ($Suite -eq 'chapter2') { $outputPath = Join-Path $workspacePath ('build\chapter2-qa\' + $Profile) }
if ($Suite -eq 'chapter3') { $outputPath = Join-Path $workspacePath ('build\chapter3-qa\' + $Profile) }
if ($Suite -eq 'chapter4') { $outputPath = Join-Path $workspacePath ('build\chapter4-qa\' + $Profile) }
if ($Suite -eq 'recovery') { $outputPath = Join-Path $workspacePath 'build\recovery-qa' }
if ($Suite -eq 'desk') { $outputPath = Join-Path $workspacePath 'build\desk-qa' }
if ($Suite -eq 'events') { $outputPath = Join-Path $workspacePath 'build\events-qa' }
if ($Suite -eq 'desk_assets') { $outputPath = Join-Path $workspacePath 'build\desk-assets-qa' }
if ($Suite -eq 'studio') { $outputPath = Join-Path $workspacePath 'build\studio-qa' }
if ($Suite -eq 'career') { $outputPath = Join-Path $workspacePath 'build\career-qa' }
if ($Suite -eq 'chapter5') { $outputPath = Join-Path $workspacePath ('build\chapter5-qa\' + $Profile) }
if ($Suite -eq 'chapter6') { $outputPath = Join-Path $workspacePath ('build\chapter6-qa\' + $Profile) }
if ($Suite -eq 'chapter4_edge') { $outputPath = Join-Path $workspacePath 'build\chapter4-qa\edge' }
if ($Suite -eq 'browser') { $outputPath = Join-Path $workspacePath 'build\browser-qa' }
if ($Suite -eq 'arcade') { $outputPath = Join-Path $workspacePath 'build\arcade-qa' }
if ($Suite -eq 'tickets') { $outputPath = Join-Path $workspacePath 'build\tickets-qa' }
if ($Suite -eq 'evidence') { $outputPath = Join-Path $workspacePath 'build\evidence-qa' }
if ($Suite -eq 'npc_pr') { $outputPath = Join-Path $workspacePath 'build\npc-pr-qa' }
if ($Suite -eq 'delegation') { $outputPath = Join-Path $workspacePath 'build\delegation-qa' }
if ($Suite -eq 'art') { $outputPath = Join-Path $workspacePath 'build\art-qa' }
if ($Suite -eq 'epilogue') { $outputPath = Join-Path $workspacePath 'build\epilogue-qa' }
if ($Suite -eq 'chapter7') { $outputPath = Join-Path $workspacePath 'build\chapter7-qa' }
if ($Suite -eq 'chapter8') { $outputPath = Join-Path $workspacePath ('build\chapter8-qa\' + $Profile) }
if ($Suite -eq 'chapter9') { $outputPath = Join-Path $workspacePath ('build\chapter9-qa\' + $Profile) }
if ($Suite -in @('chapter10', 'chapter11', 'chapter12')) { $outputPath = Join-Path $workspacePath ('build\' + $Suite + '-qa\' + $Profile) }
if ($Suite -eq 'slots') { $outputPath = Join-Path $workspacePath 'build\slots-qa' }
New-Item -ItemType Directory -Path $qaPath, $outputPath -Force | Out-Null
$buildIgnore = Join-Path $workspacePath 'build\.gdignore'
if (-not (Test-Path -LiteralPath $buildIgnore)) { [IO.File]::WriteAllText($buildIgnore, '') }

foreach ($entry in @('scripts', 'scenes', 'shaders', 'content', 'audio', 'tests', 'icon.svg')) {
    Copy-Item -LiteralPath (Join-Path $workspacePath $entry) -Destination $qaPath -Recurse
}
$projectText = [IO.File]::ReadAllText((Join-Path $workspacePath 'project.godot'))
$projectText = $projectText.Replace('config/name="Developer Life Simulator"', ('config/name="' + $qaName + '"'))
[IO.File]::WriteAllText((Join-Path $qaPath 'project.godot'), $projectText, [Text.UTF8Encoding]::new($false))
$previousOutput = $env:CODIEN_QA_OUTPUT
$env:CODIEN_QA_OUTPUT = $outputPath
# The bundled Node and Git (~220 MB) are used in place rather than copied into every QA project.
$previousRuntime = $env:DLS_RUNTIME_DIR
$env:DLS_RUNTIME_DIR = Join-Path $workspacePath 'runtime'
try {
    # The headless editor sometimes exits non-zero without printing an error (seen on fresh copies);
    # a second pass finishes the import. Script or import errors still fail on the spot.
    $importLog = Join-Path $outputPath 'import.log'
    $importOutput = & $enginePath --headless --path $qaPath --editor --quit 2>&1
    $importExitCode = $LASTEXITCODE
    $importOutput | Set-Content -LiteralPath $importLog
    if ($importExitCode -ne 0 -and -not ($importOutput -match 'SCRIPT ERROR:|ERROR:')) {
        Write-Host ('Godot import exited with ' + $importExitCode + ' and no error; retrying once.')
        $importOutput = & $enginePath --headless --path $qaPath --editor --quit 2>&1
        $importExitCode = $LASTEXITCODE
        $importOutput | Add-Content -LiteralPath $importLog
    }
    if ($importExitCode -ne 0 -or ($importOutput -match 'SCRIPT ERROR:|ERROR:')) { throw ('Godot import failed. See ' + $importLog) }
    Write-Host 'Godot import checked.'
    $preflight = & $enginePath --headless --path $qaPath res://tests/preflight.tscn --max-fps 120 --quit-after 600 2>&1
    $preflight | Set-Content -LiteralPath (Join-Path $outputPath 'preflight.log')
    if ($LASTEXITCODE -ne 0 -or -not ($preflight -match 'QA_PREFLIGHT_OK') -or ($preflight -match 'SCRIPT ERROR:|ERROR:')) { throw ('QA compilation failed. See ' + (Join-Path $outputPath 'preflight.log')) }
    $scenePath = 'res://tests/' + $Suite + '_test.tscn'
    $resultTag = $Suite.ToUpper() + '_QA'
    $stages = if ($Suite -eq 'chapter2') { @('before', 'after', 'finale') } elseif ($Suite -eq 'chapter3') { @('before', 'after') } elseif ($Suite -in @('chapter4', 'chapter5')) { @('before', 'after') } elseif ($Suite -eq 'recovery') { @('before', 'after') } elseif ($Suite -eq 'chapter' -and $Profile -eq 'resume') { @('before', 'review', 'after') } else { @('') }
    foreach ($stage in $stages) {
        $runArgs = @('--path', $qaPath, $scenePath, '--max-fps', '120', '--quit-after', '72000')
        if ($EngineVerbose) { $runArgs += '--verbose' }
        $userArgs = @()
        if ($Screenshots) { $userArgs += '--screenshots' } else { $runArgs = @('--headless') + $runArgs }
        if ($Suite -in @('chapter', 'chapter2', 'chapter3', 'chapter4', 'chapter5', 'chapter6', 'chapter7', 'chapter8', 'chapter9', 'chapter10', 'chapter11', 'chapter12')) { $userArgs += @('--profile', $Profile) }
        if ($stage) { $userArgs += @('--stage', $stage) }
        if ($userArgs.Count -gt 0) { $runArgs += @('--') + $userArgs }
        $logName = if ($stage) { 'tests_' + $stage + '.log' } else { 'tests.log' }
        $logPath = Join-Path $outputPath $logName
        $testOutput = & $enginePath @runArgs 2>&1 | Tee-Object -FilePath $logPath
        $testExitCode = $LASTEXITCODE
        $testOutput | Write-Output
        if ($testExitCode -ne 0 -or -not ($testOutput -match ($resultTag + ': \d+ checks, 0 failures')) -or ($testOutput -match 'SCRIPT ERROR:|ERROR:')) {
            throw ('Gameplay checks failed. See ' + $logPath)
        }
    }
    Write-Host ('QA output: ' + $outputPath)
} finally {
    $env:CODIEN_QA_OUTPUT = $previousOutput
    $env:DLS_RUNTIME_DIR = $previousRuntime
    # Keep the isolated project and save for debugging; no player files are modified or deleted.
    Write-Host ('Isolated QA project: ' + $qaPath)
}
