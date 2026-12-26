param(
    [string]$Device = "fr165m",
    [int[]]$Sizes = @(100, 500, 1000, 5000),
    [switch]$National,
    [string]$Key = "keys/developer_key.der"
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$work = Join-Path $env:TEMP "station-hop-measure"
if (Test-Path $work) {
    Remove-Item -Recurse -Force $work
}
New-Item -ItemType Directory -Path $work -Force | Out-Null

foreach ($item in @("source", "resources", "scripts", "keys", "tools", "data/fixtures")) {
    $src = Join-Path $root $item
    if (Test-Path $src) {
        Copy-Item -Recurse -Force $src (Join-Path $work $item)
    }
}
Copy-Item (Join-Path $root "manifest.xml") $work
Copy-Item (Join-Path $root "monkey.jungle") $work

$results = @()

function Get-MemoryResult {
    param([string]$Label)
    Push-Location $work
    try {
        $output = & (Join-Path $work "scripts/test.ps1") -Device $Device -Key $Key -TestFilter "testMemoryStats" *>&1
    }
    finally {
        Pop-Location
    }
    $text = $output -join "`n"
    if ($text -notmatch "PASSED") {
        throw "tests failed for $Label`n$text"
    }
    $match = [regex]::Match($text, "memory used=(\d+) total=(\d+) free=(\d+)")
    if (-not $match.Success) {
        throw "memory line not found for $Label`n$text"
    }
    return [pscustomobject]@{
        usedMemory = [int]$match.Groups[1].Value
        totalMemory = [int]$match.Groups[2].Value
        freeMemory = [int]$match.Groups[3].Value
    }
}

function Add-Result {
    param(
        [string]$Label,
        [int]$Count,
        [pscustomobject]$Memory
    )
    $script:results += [pscustomobject]@{
        label = $Label
        count = $Count
        usedMemory = $Memory.usedMemory
        totalMemory = $Memory.totalMemory
        freeMemory = $Memory.freeMemory
    }
    Write-Host ("{0}: used={1} total={2} free={3}" -f $Label, $Memory.usedMemory, $Memory.totalMemory, $Memory.freeMemory)
}

# The committed kanto/kansai dataset.
$committed = Get-MemoryResult -Label "committed-kanto-kansai"
Add-Result -Label "committed-kanto-kansai" -Count 3973 -Memory $committed

foreach ($size in $Sizes) {
    $count = $size
    python (Join-Path $root "tools/make_synthetic_dataset.py") `
        --count $count `
        --output (Join-Path $work "data/measure/synthetic-$size.json") `
        --mc-output (Join-Path $work "source/StationData.mc")
    if ($LASTEXITCODE -ne 0) {
        throw "generation failed for synthetic-$size"
    }
    $memory = Get-MemoryResult -Label "synthetic-$size"
    Add-Result -Label "synthetic-$size" -Count $count -Memory $memory
}

if ($National) {
    python (Join-Path $root "tools/station_pipeline.py") `
        --input (Join-Path $root "data/raw/N02-24_GML.zip") `
        --output (Join-Path $work "data/measure/national.json") `
        --mc-output (Join-Path $work "source/StationData.mc") `
        --regions japan `
        --downloaded 2026-12-26
    if ($LASTEXITCODE -ne 0) {
        throw "generation failed for national"
    }
    $memory = Get-MemoryResult -Label "national"
    Add-Result -Label "national" -Count 9033 -Memory $memory
}

$outDir = Join-Path $root "data/measure"
New-Item -ItemType Directory -Path $outDir -Force | Out-Null
$results | ConvertTo-Json | Set-Content (Join-Path $outDir "results.json") -Encoding UTF8
$results | Format-Table -AutoSize
