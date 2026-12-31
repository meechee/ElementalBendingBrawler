# Windows version of tools/run_tests.sh. Run from anywhere:
#   powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1
#   powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1 fighter
# Set $env:GODOT to the Godot 4.8 console executable if `godot` is not on PATH,
# for example:  $env:GODOT = "C:\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
#
# Every Godot run has a time limit, so a hung engine fails the run instead of
# blocking it. Limits in seconds can be changed with $env:IMPORT_TIMEOUT,
# $env:CHECK_TIMEOUT and $env:TEST_TIMEOUT.
param([string]$Filter = "")
$ErrorActionPreference = "Continue"
Set-Location (Join-Path $PSScriptRoot "..")
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
$logDir = Join-Path "build" "test-logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$fail = $false

function Get-Limit([string]$Name, [int]$Default) {
    $value = [Environment]::GetEnvironmentVariable($Name)
    if ($value) { return [int]$value } else { return $Default }
}

# Runs Godot with a time limit. Writes stdout and stderr to $Log.
# Returns the exit code, or 124 if the run was stopped for taking too long.
function Invoke-Godot([string[]]$GodotArgs, [string]$Log, [int]$TimeoutSec) {
    $errLog = "$Log.err"
    $p = Start-Process -FilePath $godot -ArgumentList $GodotArgs -NoNewWindow -PassThru `
        -RedirectStandardOutput $Log -RedirectStandardError $errLog
    $null = $p.Handle   # without this, ExitCode is empty after the process ends
    $code = 124
    if ($p.WaitForExit($TimeoutSec * 1000)) {
        $p.WaitForExit()
        $code = $p.ExitCode
    } else {
        # The console build of Godot starts the real engine as a child, so
        # stop the whole tree.
        if ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows) {
            & taskkill /PID $p.Id /T /F 2>&1 | Out-Null
        } else {
            $p.Kill($true)
        }
        Add-Content -Path $Log -Value "TIMEOUT after ${TimeoutSec}s: $($GodotArgs -join ' ')"
    }
    if (Test-Path $errLog) {
        Get-Content $errLog | Add-Content -Path $Log
        Remove-Item $errLog -ErrorAction SilentlyContinue
    }
    return $code
}

$version = (& $godot --version | Select-Object -First 1)
Write-Host "== Godot: $version"
$want = (Get-Content ".godot-version" -Raw).Trim()
if (-not "$version".StartsWith($want)) { Write-Host "!! Expected Godot $want (see .godot-version)"; $fail = $true }

Write-Host "== Import"
$limit = Get-Limit "IMPORT_TIMEOUT" 600
$code = Invoke-Godot @("--headless", "--path", ".", "--import") (Join-Path $logDir "import.log") $limit
if ($code -eq 124) { Write-Host "!! Import timed out after ${limit}s"; $fail = $true }

Write-Host "== Load every script, shader, scene and resource"
$checkLog = Join-Path $logDir "check.log"
$limit = Get-Limit "CHECK_TIMEOUT" 180
$code = Invoke-Godot @("--headless", "--path", ".", "-s", "tools/check_scripts.gd") $checkLog $limit
if ($code -eq 124) { Write-Host "!! Script check timed out after ${limit}s"; $fail = $true }
Select-String -Path $checkLog -Pattern "CHECK" | ForEach-Object { Write-Host $_.Line }
if (-not (Select-String -Path $checkLog -Pattern "^CHECK_RESULT files=[1-9][0-9]* failed=0$")) {
    Write-Host "!! Script check failed"; $fail = $true
}

Write-Host "== Tests"
$testLog = Join-Path $logDir "tests.log"
$expected = @(Get-ChildItem tests -Recurse -Filter "test_*.gd" | Select-String -Pattern "^func test_").Count
$testArgs = @("--headless", "--path", ".", "--fixed-fps", "60", "-s", "tests/run_tests.gd")
if ($Filter) { $testArgs += @("--", $Filter) }
$limit = Get-Limit "TEST_TIMEOUT" 900
$code = Invoke-Godot $testArgs $testLog $limit
if ($code -eq 124) { Write-Host "!! Tests timed out after ${limit}s" }
Select-String -Path $testLog -Pattern "^(FAIL|        )" | ForEach-Object { Write-Host $_.Line }
$result = "$((Select-String -Path $testLog -Pattern '^TEST_RESULT' | Select-Object -First 1).Line)"
if ($result) { Write-Host $result } else { Write-Host "!! No TEST_RESULT line: the runner did not finish" }
if ($code -ne 0) { Write-Host "!! Test run exited with $code"; $fail = $true }
if ($Filter) {
    if ($result -notmatch " failed=0 ") { $fail = $true }
} elseif ($result -notmatch "^TEST_RESULT run=$expected passed=$expected failed=0 ") {
    Write-Host "!! Expected exactly $expected tests to run and pass"; $fail = $true
}

Write-Host "== Engine errors in logs"
$errors = Select-String -Path $checkLog, $testLog `
    -Pattern "SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR:|Failed to load|Cannot open file|^TIMEOUT"
if ($errors) {
    $errors | ForEach-Object { Write-Host "$($_.Filename):$($_.LineNumber):$($_.Line)" }
    Write-Host "!! Engine reported errors"; $fail = $true
} else { Write-Host "none" }

if ($fail) { Write-Host "CHECKS FAILED"; exit 1 } else { Write-Host "ALL CHECKS PASSED"; exit 0 }
