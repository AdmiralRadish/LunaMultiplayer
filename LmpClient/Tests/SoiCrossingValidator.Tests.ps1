$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot '..\Systems\VesselPositionSys\SoiCrossingValidator.cs'
if (-not ('LmpClient.Systems.VesselPositionSys.SoiCrossingValidator' -as [type])) {
    Add-Type -Path $source
}

$script:passed = 0
function Test-Crossing(
    [string]$Name, [bool]$Expected,
    [double]$Start, [double]$End, [double]$Crossing,
    [double]$Radius, [double]$AtCrossing, [double]$Before,
    [double]$After, [bool]$Outbound
) {
    $actual = [LmpClient.Systems.VesselPositionSys.SoiCrossingValidator]::IsValid(
        $Start, $End, $Crossing, $Radius, $AtCrossing, $Before, $After, $Outbound)
    if ($actual -ne $Expected) { throw "$Name : expected $Expected, got $actual" }
    $script:passed++
    Write-Output "PASS $Name"
}

$radius = 924648000.0
Test-Crossing 'outbound crossing' $true 10 20 15 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'inbound crossing' $true 10 20 15 $radius $radius ($radius + 100) ($radius - 100) $false
Test-Crossing 'crossing at interval start' $true 10 20 10 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'crossing at interval end' $true 10 20 20 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'already far outside' $false 10 20 15 $radius (50 * $radius) (49 * $radius) (50 * $radius) $true
Test-Crossing 'already outside on both sides' $false 10 20 15 $radius $radius ($radius + 100) ($radius + 200) $true
Test-Crossing 'inside on both sides' $false 10 20 15 $radius $radius ($radius - 100) ($radius - 200) $false
Test-Crossing 'wrong crossing direction' $false 10 20 15 $radius $radius ($radius + 100) ($radius - 100) $true
Test-Crossing 'tangent without crossing' $false 10 20 15 $radius $radius $radius $radius $true
Test-Crossing 'crossing before interval' $false 10 20 9 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'crossing after interval' $false 10 20 21 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'reversed interval' $false 20 10 15 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'zero interval' $false 10 10 10 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'NaN time' $false ([double]::NaN) 20 15 $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'infinite crossing time' $false 10 20 ([double]::PositiveInfinity) $radius $radius ($radius - 100) ($radius + 100) $true
Test-Crossing 'infinite crossing distance' $false 10 20 15 $radius ([double]::PositiveInfinity) ($radius - 100) ($radius + 100) $true
Test-Crossing 'negative distance' $false 10 20 15 $radius $radius -1 ($radius + 100) $true
Test-Crossing 'zero sphere' $false 10 20 15 0 0 0 1 $true
Test-Crossing 'large boundary residual' $false 10 20 15 $radius ($radius + 1000) ($radius - 100) ($radius + 100) $true
Write-Output "PASS $script:passed SOI crossing validation cases"