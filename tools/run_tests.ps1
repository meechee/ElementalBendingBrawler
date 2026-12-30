# Windows version of tools/run_tests.sh. Run from the repo root:
#   powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1
# Set $env:GODOT to the Godot 4.8 console executable if `godot` is not on PATH,
# for example:  $env:GODOT = "C:\Tools\Godot_v4.8-stable_win64_console.exe"
#
# NOTE: written in a Linux container and not yet run on Windows. The Linux
# script is the one CI uses; treat this as unverified until it has run once.
$ErrorActionPreference = "Continue"
Set-Location (Join-Path $PSScriptRoot "..")
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
$logDir = "build\test-logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$fail = $false

& $godot --headless --path . --import *> "$logDir\import.log"

Write-Host "== Load every script, shader, scene and resource"
& $godot --headless --path . -s tools/check_scripts.gd *> "$logDir\check.log"
$check = Select-String -Path "$logDir\check.log" -Pattern "^CHECK_RESULT files=[1-9][0-9]* failed=0$"
if (-not $check) { Write-Host "!! Script check failed"; $fail = $true }

Write-Host "== Tests"
$expected = (Get-ChildItem tests -Recurse -Filter "test_*.gd" | Select-String -Pattern "^func test_").Count
& $godot --headless --path . --fixed-fps 60 -s tests/run_tests.gd *> "$logDir\tests.log"
Select-String -Path "$logDir\tests.log" -Pattern "^(FAIL|        )" | ForEach-Object { $_.Line }
$result = (Select-String -Path "$logDir\tests.log" -Pattern "^TEST_RESULT").Line
Write-Host $result
if ($result -notmatch "^TEST_RESULT run=$expected passed=$expected failed=0 ") {
    Write-Host "!! Expected exactly $expected tests to run and pass"; $fail = $true
}

Write-Host "== Engine errors in logs"
$errors = Select-String -Path "$logDir\check.log", "$logDir\tests.log" -Pattern "SCRIPT ERROR|SHADER ERROR|Parse Error|^ERROR:|Failed to load|Cannot open file"
if ($errors) { $errors | ForEach-Object { $_.Line }; Write-Host "!! Engine reported errors"; $fail = $true } else { Write-Host "none" }

if ($fail) { Write-Host "CHECKS FAILED"; exit 1 } else { Write-Host "ALL CHECKS PASSED"; exit 0 }
