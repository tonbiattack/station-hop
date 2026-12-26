param(
    [string]$Device = "fr165m",
    [string]$Output = "bin/station-hop.prg",
    [string]$Key = "keys/developer_key.der",
    [string]$Jungle = "monkey.jungle",
    [switch]$Test,
    [switch]$Release,
    [switch]$Stats
)

$ErrorActionPreference = "Stop"

function Find-ConnectIqSdk {
    if ($env:CONNECTIQ_HOME -and (Test-Path $env:CONNECTIQ_HOME)) {
        return $env:CONNECTIQ_HOME
    }
    $root = Join-Path $env:APPDATA "Garmin\ConnectIQ\Sdks"
    if (-not (Test-Path $root)) {
        throw "Connect IQ SDK not found. Set CONNECTIQ_HOME or install the SDK."
    }
    $sdk = Get-ChildItem $root -Directory -Filter "connectiq-sdk-*" |
        Sort-Object Name -Descending |
        Select-Object -First 1
    if (-not $sdk) {
        throw "No connectiq-sdk-* directory found under $root"
    }
    return $sdk.FullName
}

$sdk = Find-ConnectIqSdk
$monkeyc = Join-Path $sdk "bin\monkeyc.bat"
if (-not (Test-Path $monkeyc)) {
    throw "monkeyc.bat not found in $sdk"
}
if (-not (Test-Path $Key)) {
    throw "Signing key not found: $Key. Create one with scripts/new-key.ps1 (never commit it)."
}

$outDir = Split-Path -Parent $Output
if ($outDir -and -not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

$args = @("-f", $Jungle, "-d", $Device, "-o", $Output, "-y", $Key)
if ($Test) { $args += "-t" }
if ($Release) { $args += "-r" }
if ($Stats) { $args += "--build-stats", "0" }

Write-Host "SDK: $sdk"
Write-Host "Device: $Device"
Write-Host "Output: $Output"
& $monkeyc @args
if ($LASTEXITCODE -ne 0) {
    throw "monkeyc failed with exit code $LASTEXITCODE"
}
Write-Host "BUILD SUCCESSFUL"
