param([ValidateSet('disabled', 'invalid', 'enabled')][string]$Case = 'enabled')

$ErrorActionPreference = 'Stop'
$selectedId = '072037ec-baa0-4003-b689-1ade3738e2f4'
switch ($Case) {
    'disabled' { Remove-Item Env:LMP_SOI_DIAGNOSTIC_VESSEL -ErrorAction SilentlyContinue }
    'invalid' { $env:LMP_SOI_DIAGNOSTIC_VESSEL = 'not-a-guid' }
    'enabled' { $env:LMP_SOI_DIAGNOSTIC_VESSEL = $selectedId }
}

$stubs = @'
public struct Vector3d {
    public double x, y, z;
    public double magnitude { get { return System.Math.Sqrt(x*x + y*y + z*z); } }
}
public class CelestialBody { public string bodyName; public int flightGlobalsIndex; public double sphereOfInfluence; }
public class Orbit {
    public CelestialBody referenceBody;
    public Vector3d pos, vel;
    public double epoch, semiMajorAxis, eccentricity, inclination, LAN, argumentOfPeriapsis, meanAnomalyAtEpoch;
}
public class ProtoVessel { public double lastUT; }
public class Vessel {
    public System.Guid id;
    public Orbit orbit;
    public CelestialBody mainBody;
    public ProtoVessel protoVessel;
    public bool loaded, packed;
    public string situation;
}
public static class Planetarium { public static double GetUniversalTime() { return 100.5; } }
public static class SoiTraceTest {
    public static void Trace(Vessel vessel, double target, string stage) {
        LmpClient.Diagnostics.SoiTimeSyncDiagnostics.Trace(vessel, target, stage);
    }
}
namespace LmpClient {
    public static class LunaLog {
        public static System.Collections.Generic.List<string> Lines = new System.Collections.Generic.List<string>();
        public static bool ThrowOnLog;
        public static void Log(string value) {
            if (ThrowOnLog) throw new System.Exception("simulated log failure");
            Lines.Add(value);
        }
    }
}
namespace LmpClient.Systems.Warp {
    public class WarpSystem {
        public static WarpSystem Singleton = new WarpSystem();
        public int CurrentSubspace = 2;
    }
}
'@
$source = Get-Content -Raw (Join-Path $PSScriptRoot '..\Diagnostics\SoiTimeSyncDiagnostics.cs')
Add-Type -TypeDefinition ($source + [Environment]::NewLine + $stubs)
[System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::GetCultureInfo('fr-FR')
$vessel = [Vessel]::new()
$vessel.id = [Guid]$selectedId
$vessel.orbit = [Orbit]::new()
$vessel.orbit.referenceBody = [CelestialBody]::new()
$vessel.orbit.referenceBody.bodyName = 'Earth'
$vessel.orbit.referenceBody.sphereOfInfluence = 924648000
$vessel.orbit.epoch = 12.5
$vessel.mainBody = $vessel.orbit.referenceBody
$vessel.protoVessel = [ProtoVessel]::new()
$vessel.protoVessel.lastUT = 99

[SoiTraceTest]::Trace($vessel, 101.5, 'before-advance')
if ($Case -ne 'enabled') {
    if ([LmpClient.LunaLog]::Lines.Count -ne 0) { throw "$Case trace unexpectedly logged" }
    Write-Output "PASS $Case tracing"
    exit 0
}

if ([LmpClient.LunaLog]::Lines.Count -ne 1) { throw 'Selected vessel did not log' }
$line = [LmpClient.LunaLog]::Lines[0]
foreach ($marker in @('stage=before-advance', "vessel=$selectedId", 'ut=100.5', 'target=101.5', 'subspace=2', 'context=time-sync:local-unloaded-update', 'cachedRadius=', 'epoch=12.5', 'lastUT=99')) {
    if (-not $line.Contains($marker)) { throw "Missing trace marker: $marker" }
}
$other = [Vessel]::new()
$other.id = [Guid]::NewGuid()
[SoiTraceTest]::Trace($other, 101.5, 'other')
[SoiTraceTest]::Trace($null, 101.5, 'null')
if ([LmpClient.LunaLog]::Lines.Count -ne 1) { throw 'Unselected vessel unexpectedly logged' }
[LmpClient.LunaLog]::ThrowOnLog = $true
[SoiTraceTest]::Trace($vessel, 101.5, 'log-failure')
[LmpClient.LunaLog]::ThrowOnLog = $false
for ($index = 0; $index -lt 205; $index++) {
    [SoiTraceTest]::Trace($vessel, 101.5, 'limit')
}
if ([LmpClient.LunaLog]::Lines.Count -ne 199) { throw 'Trace line limit was not enforced' }
Write-Output 'PASS selected vessel, invariant formatting, failure isolation, and line limit'