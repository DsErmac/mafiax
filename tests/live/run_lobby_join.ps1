param(
    [string]$Godot = 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe',
    [switch]$ForceRelay
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$runDir = Join-Path $project ('builds\test-logs\windows\live-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $runDir | Out-Null
$idPath = Join-Path $runDir 'lobby-id'
$script = 'res://tests/live/lobby_join_live.gd'
$projectArg = '"' + $project + '"'
$idArg = '"' + $idPath + '"'

if (-not (Test-Path (Join-Path $project 'config\eos_credentials.cfg'))) {
    throw 'Live EOS credentials are missing from config/eos_credentials.cfg.'
}

$previousRelaySetting = $env:TEST_FORCE_EOS_RELAY
if ($ForceRelay) { $env:TEST_FORCE_EOS_RELAY = '1' }
try {
    $hostRun = Start-Process -FilePath $Godot -WorkingDirectory $project -ArgumentList @('--headless', '--path', $projectArg, '--script', $script, '--', 'host', $idArg) -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $runDir 'host.out') -RedirectStandardError (Join-Path $runDir 'host.err')
    Start-Sleep -Seconds 5
    $clientRun = Start-Process -FilePath $Godot -WorkingDirectory $project -ArgumentList @('--headless', '--path', $projectArg, '--script', $script, '--', 'client', $idArg) -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $runDir 'client.out') -RedirectStandardError (Join-Path $runDir 'client.err')
} finally {
    if ($ForceRelay) {
        if ($null -eq $previousRelaySetting) {
            Remove-Item Env:TEST_FORCE_EOS_RELAY -ErrorAction SilentlyContinue
        } else {
            $env:TEST_FORCE_EOS_RELAY = $previousRelaySetting
        }
    }
}

$hostDone = $hostRun.WaitForExit(120000)
$clientDone = $clientRun.WaitForExit(110000)
if (-not $hostDone) { Stop-Process -Id $hostRun.Id -Force }
if (-not $clientDone) { Stop-Process -Id $clientRun.Id -Force }

$failed = -not ($hostDone -and $clientDone)
foreach ($side in @('host', 'client')) {
    $stdout = Join-Path $runDir "$side.out"
    $stderr = Join-Path $runDir "$side.err"
    $lines = @(Select-String -Path $stdout, $stderr -Pattern '^(PASS |FAIL |SCRIPT ERROR|ERROR:)')
    $lines | Where-Object { $_.Line -notmatch 'resources still in use at exit|RID allocations .* leaked at exit' } | ForEach-Object { Write-Output "$side`: $($_.Line)" }
    $bad = @($lines | Where-Object { $_.Line -match '^(FAIL |SCRIPT ERROR|ERROR:)' -and $_.Line -notmatch 'resources still in use at exit|RID allocations .* leaked at exit' })
    $passed = @(Select-String -Path $stdout -Pattern '^PASS live named EOS P2P lobby join').Count -gt 0
    if ($bad.Count -gt 0 -or -not $passed) { $failed = $true }
}

Write-Output "host_exit=$($hostRun.ExitCode) client_exit=$($clientRun.ExitCode) logs=$runDir"
if ($hostRun.ExitCode -ne 0 -or $clientRun.ExitCode -ne 0) { $failed = $true }
if ($failed) { exit 1 }
exit 0
