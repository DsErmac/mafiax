param([string]$Godot = 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe')

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$runDir = Join-Path $project ('builds\test-logs\windows\quick-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $runDir | Out-Null
$idPath = Join-Path $runDir 'lobby-id'
$script = 'res://tests/live/quick_match_live.gd'
$projectArg = '"' + $project + '"'
$idArg = '"' + $idPath + '"'
if (-not (Test-Path (Join-Path $project 'config\eos_credentials.cfg'))) {
    throw 'Live EOS credentials are missing from config/eos_credentials.cfg.'
}
$runs = @{}
$env:TEST_QUICK_TRACE = '1'
$env:TEST_EOS_BUCKET = 'mafiax-quick-' + [guid]::NewGuid().ToString('N').Substring(0, 16)
foreach ($side in @('host', 'client1', 'client2')) {
    $runs[$side] = Start-Process -FilePath $Godot -WorkingDirectory $project -ArgumentList @('--headless', '--path', $projectArg, '--script', $script, '--', $side, $idArg) -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $runDir "$side.out") -RedirectStandardError (Join-Path $runDir "$side.err")
    if ($side -eq 'host') {
        $deadline = (Get-Date).AddSeconds(45)
        while (-not (Test-Path -LiteralPath $idPath) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 250 }
    } else {
        Start-Sleep -Seconds 4
    }
}
Remove-Item Env:TEST_QUICK_TRACE
Remove-Item Env:TEST_EOS_BUCKET
$failed = $false
foreach ($side in @('host', 'client1', 'client2')) {
    $run = $runs[$side]
    if (-not $run.WaitForExit(130000)) {
        Stop-Process -Id $run.Id -Force
        $failed = $true
    }
    $out = Join-Path $runDir "$side.out"
    $err = Join-Path $runDir "$side.err"
    $lines = @(Select-String -Path $out, $err -Pattern '^(PASS |FAIL |SCRIPT ERROR|ERROR:)')
    $lines | Where-Object { $_.Line -notmatch 'resources still in use at exit|RID allocations .* leaked at exit' } | ForEach-Object { Write-Output "$side`: $($_.Line)" }
    if (@($lines | Where-Object { $_.Line -match '^(FAIL |SCRIPT ERROR|ERROR:)' -and $_.Line -notmatch 'resources still in use at exit|RID allocations .* leaked at exit' }).Count -gt 0 -or
        @(Select-String -Path $out -Pattern '^PASS quick EOS matchmaking').Count -eq 0 -or $run.ExitCode -ne 0) {
        $failed = $true
    }
}
Write-Output "logs=$runDir"
if ($failed) { exit 1 }
