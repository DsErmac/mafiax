param(
    [string]$Godot = 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe',
    [string]$Only = '',
    [switch]$NetOnly
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$logs = Join-Path $project 'builds\test-logs\windows'
New-Item -ItemType Directory -Force -Path $logs | Out-Null
$failed = $false

function Run-Godot {
    param([string]$Script, [string]$Tag, [string[]]$UserArgs = @())
    $stem = "$($Script.Replace('.gd', ''))-$Tag"
    $stdout = Join-Path $logs "$stem.out"
    $stderr = Join-Path $logs "$stem.err"
    $args = @('--headless', '--path', ('"' + $project + '"'), '--script', "res://tests/$Script")
    if ($UserArgs.Count -gt 0) { $args += '--'; $args += $UserArgs }
    return [pscustomobject]@{
        Process = (Start-Process -FilePath $Godot -ArgumentList $args -WorkingDirectory $project -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr)
        Out = $stdout
        Err = $stderr
        Tag = $Tag
    }
}

function Finish-Godot {
    param($Run, [int]$TimeoutSeconds)
    if (-not $Run.Process.WaitForExit($TimeoutSeconds * 1000)) {
        Stop-Process -Id $Run.Process.Id -Force
        Write-Output "$($Run.Tag): TIMEOUT"
        $script:failed = $true
        return
    }
    $Run.Process.Refresh()
    $passes = @(Select-String -Path $Run.Out -Pattern '^PASS ').Count
    $failures = @(Select-String -Path $Run.Out, $Run.Err -Pattern '^FAIL |SCRIPT ERROR').Count
    $exitCode = $Run.Process.ExitCode
    $exitLabel = if ($null -eq $exitCode) { 'unavailable' } else { [string]$exitCode }
    Write-Output "$($Run.Tag): $passes pass, $failures fail, exit $exitLabel"
    if ($passes -eq 0 -or $failures -gt 0 -or ($null -ne $exitCode -and $exitCode -ne 0)) {
        $script:failed = $true
        Get-Content $Run.Out, $Run.Err | Select-String '^FAIL |SCRIPT ERROR' | Select-Object -First 5
    }
}

if (-not $NetOnly) {
    $units = @('m1_smoke', 'm3_eos_config', 'm4_state_machine', 'm5_logic', 'm6_logic',
        'm8_logic', 'm9_logic', 'm10_logic', 'm11_logic', 'm12_logic', 'm14_logic',
        'm15_logic', 'm16_touch_runtime', 'm16_button_fit', 'm16_host_lifecycle',
        'm24_spectator_ui', 'm25_profile_ui', 'm26_accessibility_ui', 'm27_appearance_ui',
        'm28_singleplayer', 'm29_cutscenes', 'm31_feedback', 'm33_dossier_ui', 'm36_training',
        'm37_ending_cinematics', 'm38_case_replay', 'm39_quick_chat', 'm41_living_town',
        'm42_reconnect')
    foreach ($unit in $units) {
        if ($Only -and $unit -notmatch $Only) { continue }
        $run = Run-Godot "$unit.gd" $unit
        Finish-Godot $run 90
    }
}

$nets = @(
    @{ Script = 'm2_net'; Server = @(); Clients = @('') },
    @{ Script = 'm4_net'; Server = @(); Clients = @('') },
    @{ Script = 'm5_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm6_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm7_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm8_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm9_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm10_win_net'; Server = @('mafia'); Clients = @('mafia', 'mafia') },
    @{ Script = 'm10_win_net'; Server = @('town'); Clients = @('town', 'town', 'town') },
    @{ Script = 'm11_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm10_leave_net'; Server = @('quit'); Clients = @('quit', 'quit') },
    @{ Script = 'm10_leave_net'; Server = @('host'); Clients = @('host') },
    @{ Script = 'm10_leave_net'; Server = @('leave'); Clients = @('leave', 'leave', 'leave', 'leave late') },
    @{ Script = 'm13_net'; Server = @(); Clients = @('') },
    @{ Script = 'm14_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm16_ui_net'; Server = @(); Clients = @('', '', '', '') },
    @{ Script = 'm18_multi_mafia_net'; Server = @(); Clients = @('', '', '', '', '') },
    @{ Script = 'm19_replay_net'; Server = @(); Clients = @('', '') },
    @{ Script = 'm31_gather_net'; Server = @(); Clients = @('') }
)

$case = 0
foreach ($net in $nets) {
    if ($Only -and $net.Script -notmatch $Only) { continue }
    $case++
    $runs = @()
    $runs += Run-Godot "$($net.Script).gd" "case$case-server" (@('server') + $net.Server)
    Start-Sleep -Seconds 4
    $clientNumber = 0
    foreach ($clientArgs in $net.Clients) {
        $clientNumber++
        $args = @('client') + @($clientArgs -split ' ' | Where-Object { $_ })
        $runs += Run-Godot "$($net.Script).gd" "case$case-client$clientNumber" $args
        Start-Sleep -Seconds 2
    }
    foreach ($run in $runs) { Finish-Godot $run 240 }
}

if ($failed) { exit 1 }
exit 0
