param(
    [string]$Device = "fr165m",
    [string]$Key = "keys/developer_key.der",
    [string]$TestFilter = ""
)

$ErrorActionPreference = "Stop"

$buildScript = Join-Path $PSScriptRoot "build.ps1"
$testPrg = "bin/station-hop-test.prg"
& $buildScript -Device $Device -Output $testPrg -Key $Key -Test
if ($LASTEXITCODE -ne 0) {
    throw "Test build failed"
}

$sdk = $null
if ($env:CONNECTIQ_HOME -and (Test-Path $env:CONNECTIQ_HOME)) {
    $sdk = $env:CONNECTIQ_HOME
} else {
    $root = Join-Path $env:APPDATA "Garmin\ConnectIQ\Sdks"
    $sdk = (Get-ChildItem $root -Directory -Filter "connectiq-sdk-*" |
        Sort-Object Name -Descending |
        Select-Object -First 1).FullName
}
$monkeydo = Join-Path $sdk "bin\monkeydo.bat"
$simulator = Join-Path $sdk "bin\simulator.exe"

$sim = Get-Process simulator -ErrorAction SilentlyContinue
if (-not $sim) {
    Write-Host "Starting Connect IQ simulator for $Device..."
    Start-Process -FilePath $simulator -ArgumentList "--device", $Device | Out-Null
    Start-Sleep -Seconds 5
}

$args = @($testPrg, $Device, "/t")
if ($TestFilter -ne "") {
    $args += $TestFilter
}

$output = & $monkeydo @args 2>&1
$output | ForEach-Object { Write-Host $_ }
if ($LASTEXITCODE -ne 0) {
    throw "monkeydo failed with exit code $LASTEXITCODE"
}
if (($output -join "`n") -notmatch "PASSED") {
    throw "Unit tests did not report PASSED"
}
