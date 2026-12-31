# Windows version of tools/check_display.sh. Launches the real game in each
# display choice and checks how the window opened and what it settled as.
# Windows open and close on screen for about a minute while it runs.
#   powershell -ExecutionPolicy Bypass -File tools\check_display.ps1
# Set $env:GODOT to the Godot 4.8 console executable if `godot` is not on PATH.
#
# The game is pointed at a scratch settings folder for the run (APPDATA), so
# the player's own display choice is never read or changed.
# -NoSettled skips the check of the mode the system reports once the game is
# up, for a display that cannot hold a window fullscreen.
param([switch]$NoSettled)
$ErrorActionPreference = "Continue"
Set-Location (Join-Path $PSScriptRoot "..")
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
$logDir = Join-Path "build" "test-logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir "display.log"
Set-Content -Path $log -Value ""
$script:fail = $false

$scratch = Join-Path ([System.IO.Path]::GetTempPath()) ("elemental-display-" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $scratch | Out-Null
$keep = @{ APPDATA = $env:APPDATA; XDG_DATA_HOME = $env:XDG_DATA_HOME }
$env:APPDATA = $scratch
$env:XDG_DATA_HOME = $scratch

# One launch. Returns everything the game printed.
function Invoke-Game([string[]]$Switches, [string[]]$GameArgs) {
    $all = @("--path", ".") + $Switches + @("-s", "tools/check_display.gd", "--") + $GameArgs
    $out = Join-Path $logDir "display.out"
    $p = Start-Process -FilePath $godot -ArgumentList $all -NoNewWindow -PassThru `
        -RedirectStandardOutput $out -RedirectStandardError "$out.err"
    $null = $p.Handle
    if (-not $p.WaitForExit(120000)) {
        if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) {
            & taskkill /PID $p.Id /T /F 2>&1 | Out-Null
        } else {
            $p.Kill($true)
        }
        Add-Content -Path $log -Value "TIMEOUT: $($all -join ' ')"
    }
    $text = @()
    foreach ($f in @($out, "$out.err")) {
        if (Test-Path $f) {
            $text += Get-Content $f
            Get-Content $f | Add-Content -Path $log
            Remove-Item $f -ErrorAction SilentlyContinue
        }
    }
    return $text
}

function Clear-Saved {
    Get-ChildItem -Path $scratch -Recurse -Include "settings.cfg", "window.cfg" -ErrorAction SilentlyContinue |
        Remove-Item -Force -ErrorAction SilentlyContinue
}

function Test-Launch([string]$Name, [string]$Decision, [string]$Opened, [string]$Final, [string]$Size,
        [string[]]$Switches = @(), [string[]]$GameArgs = @()) {
    Add-Content -Path $log -Value "== $Name"
    $line = (Invoke-Game $Switches $GameArgs | Where-Object { $_ -like "DISPLAY_RESULT*" } | Select-Object -Last 1)
    $ok = $true
    if (-not $line) { $ok = $false; $line = "nothing" }
    if ($line -notlike "* decision=$Decision *") { $ok = $false }
    if ($line -notlike "* opened=$Opened *") { $ok = $false }
    if (-not $NoSettled -and $line -notlike "* settled=$Final *") { $ok = $false }
    if ($Size -ne "-" -and $line -notlike "* size=$Size *") { $ok = $false }
    # Fullscreen, once it holds, covers the whole screen.
    if (-not $NoSettled -and $Final -ne "windowed" -and $line -match " size=(\S+) screen=(\S+)" -and $Matches[1] -ne $Matches[2]) { $ok = $false }
    if ($ok) {
        Write-Output "ok    $Name"
    } else {
        Write-Output "FAIL  ${Name}: wanted decision=$Decision opened=$Opened settled=$Final size=$Size, got: $line"
        $script:fail = $true
    }
}

try {
    & $godot --headless --path . --import *> $null
    Clear-Saved
    Test-Launch "first launch: the engine opens fullscreen" "saved:fullscreen" "fullscreen" "fullscreen" "-"
    Test-Launch "--window gives a window of that size" "argument:window" "fullscreen" "windowed" "1280x720" @() @("--window=1280x720")
    Test-Launch "--display=windowed gives a window" "argument:windowed" "fullscreen" "windowed" "-" @() @("--display=windowed")
    Test-Launch "--display=exclusive" "argument:exclusive" "fullscreen" "exclusive" "-" @() @("--display=exclusive")
    Invoke-Game @() @("save=windowed") | Out-Null
    Test-Launch "a saved window: the engine opens it" "saved:windowed" "windowed" "windowed" "-"
    Test-Launch "a saved window takes the engine's --resolution" "saved:windowed" "windowed" "windowed" "1280x720" @("--resolution", "1280x720")
    Test-Launch "--fullscreen over a saved window is left alone" "command_line" "fullscreen" "fullscreen" "-" @("--fullscreen")
    Test-Launch "--display beats the saved choice" "argument:fullscreen" "windowed" "fullscreen" "-" @() @("--display=fullscreen")
    Invoke-Game @() @("save=exclusive") | Out-Null
    Test-Launch "a saved exclusive fullscreen" "saved:exclusive" "exclusive" "exclusive" "-"
    Test-Launch "--window beats the saved choice" "argument:window" "exclusive" "windowed" "960x540" @() @("--window=960x540")
    Invoke-Game @() @("save=fullscreen") | Out-Null
    Test-Launch "saved fullscreen again" "saved:fullscreen" "fullscreen" "fullscreen" "-"
    Clear-Saved
    Invoke-Game @() @("legacy=windowed") | Out-Null
    Test-Launch "a settings file from the older build" "saved:windowed+repaired" "fullscreen" "windowed" "-"
    Test-Launch "and the engine opens it right next time" "saved:windowed" "windowed" "windowed" "-"
    if (Select-String -Path $log -Pattern "SCRIPT ERROR|Parse Error" -Quiet) {
        Write-Output "!! Script errors (see $log)"
        $script:fail = $true
    }
} finally {
    $env:APPDATA = $keep.APPDATA
    $env:XDG_DATA_HOME = $keep.XDG_DATA_HOME
    Remove-Item -Recurse -Force $scratch -ErrorAction SilentlyContinue
}
if ($script:fail) { Write-Output "DISPLAY FAILED (see $log)"; exit 1 }
Write-Output "DISPLAY OK"
exit 0
