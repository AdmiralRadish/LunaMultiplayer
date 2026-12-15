$ErrorActionPreference = 'Stop'
$stubs = @'
using System;
public struct Vector3d { public double magnitude; }
public class CelestialBody { public CelestialBody referenceBody; public double sphereOfInfluence; public double gravParameter; public string bodyName; }
public class Orbit {
    public CelestialBody referenceBody;
    public double eccentricity, semiMajorAxis, meanAnomalyAtEpoch, epoch;
    public Orbit() { }
    public Orbit(Orbit source) {
        referenceBody = source.referenceBody; eccentricity = source.eccentricity; semiMajorAxis = source.semiMajorAxis;
        meanAnomalyAtEpoch = source.meanAnomalyAtEpoch; epoch = source.epoch;
    }
    public void UpdateFromOrbitAtUT(Orbit source, double ut, CelestialBody body) {
        eccentricity = source.eccentricity; semiMajorAxis = source.semiMajorAxis;
        meanAnomalyAtEpoch = source.meanAnomalyAtEpoch; referenceBody = body; epoch = ut;
    }
    public void UpdateFromUT(double ut) { }
    private double MeanMotion { get { return Math.Sqrt(referenceBody.gravParameter / Math.Pow(Math.Abs(semiMajorAxis), 3)); } }
    public double TrueAnomalyAtRadius(double radius) {
        var parameter = semiMajorAxis * (1 - eccentricity * eccentricity);
        return Math.Acos((parameter / radius - 1) / eccentricity);
    }
    public double GetDTforTrueAnomalyAtUT(double anomaly, double ut) {
        var argument = Math.Sqrt((eccentricity - 1) / (eccentricity + 1)) * Math.Tan(anomaly / 2);
        var hyperbolicAnomaly = Math.Log((1 + argument) / (1 - argument));
        var meanAnomaly = eccentricity * Math.Sinh(hyperbolicAnomaly) - hyperbolicAnomaly;
        return (meanAnomaly - meanAnomalyAtEpoch) / MeanMotion - (ut - epoch);
    }
    public Vector3d getRelativePositionAtUT(double ut) {
        var mean = meanAnomalyAtEpoch + MeanMotion * (ut - epoch);
        var anomaly = Math.Asinh(mean / eccentricity);
        for (var index = 0; index < 30; index++) {
            var delta = (eccentricity * Math.Sinh(anomaly) - anomaly - mean) / (eccentricity * Math.Cosh(anomaly) - 1);
            anomaly -= delta;
            if (Math.Abs(delta) < 1e-14) break;
        }
        return new Vector3d { magnitude = Math.Abs(semiMajorAxis) * (eccentricity * Math.Cosh(anomaly) - 1) };
    }
}
public static class SoiEscapeTest {
    public static bool Find(Orbit orbit, CelestialBody destination, double current, double step, out double crossing) {
        return LmpClient.Systems.VesselPositionSys.SoiEscapeTime.TryFind(orbit, destination, current, step, out crossing);
    }
    public static bool Transition(OrbitDriver driver, Orbit orbit, CelestialBody destination) {
        var type = typeof(LmpClient.Harmony.OrbitDriver_OnRailsSOITransition);
        var prefix = type.GetMethod("Prefix", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static);
        return (bool)prefix.Invoke(null, new object[] { driver, orbit, destination });
    }
}
public class Vessel { public Guid id = Guid.NewGuid(); public bool packed; }
public class OrbitDriver {
    public Vessel vessel;
    public Orbit orbit;
    public CelestialBody referenceBody { get { return orbit.referenceBody; } }
    public void OnRailsSOITransition(Orbit orbit, CelestialBody to) { }
}
public static class Planetarium { public static double UniversalTime; public static double GetUniversalTime() { return UniversalTime; } }
public static class TimeWarp { public static double fixedDeltaTime = 0.02; }
namespace HarmonyLib {
    [AttributeUsage(AttributeTargets.Class, AllowMultiple = true)] public class HarmonyPatch : Attribute {
        public HarmonyPatch(Type type, string name) { }
    }
    [AttributeUsage(AttributeTargets.Method)] public class HarmonyPrefix : Attribute { }
    [AttributeUsage(AttributeTargets.Method)] public class HarmonyPostfix : Attribute { }
}
namespace LmpCommon.Enums { public enum ClientState { Disconnected, Connected } }
namespace LmpClient {
    public static class MainSystem { public static LmpCommon.Enums.ClientState NetworkState; }
    public static class LunaLog { public static void Log(string message) { } public static void LogWarning(string message) { } }
}
namespace LmpClient.Diagnostics {
    public static class SoiTimeSyncDiagnostics { public static void Trace(Vessel vessel, double target, string stage, string context) { } }
}
'@
$validator = Get-Content -Raw (Join-Path $PSScriptRoot '..\Systems\VesselPositionSys\SoiCrossingValidator.cs')
$calculation = Get-Content -Raw (Join-Path $PSScriptRoot '..\Systems\VesselPositionSys\SoiEscapeTime.cs')
$patch = Get-Content -Raw (Join-Path $PSScriptRoot '..\Harmony\OrbitDriver_OnRailsSOITransition.cs')
$imports = "using System;`nusing HarmonyLib;`nusing LmpClient.Diagnostics;`nusing LmpClient.Systems.VesselPositionSys;`nusing LmpCommon.Enums;`n"
$sources = @($validator, $calculation, $patch, $stubs) | ForEach-Object { $_ -replace '(?m)^using [^\r\n]+;\r?\n', '' }
Add-Type -TypeDefinition ($imports + ($sources -join [Environment]::NewLine))
$sun = [CelestialBody]::new()
$earth = [CelestialBody]::new()
$earth.referenceBody = $sun
$earth.sphereOfInfluence = 924648000.0
$earth.gravParameter = 3.986004418e14
$fixture = [Orbit]::new()
$fixture.referenceBody = $earth
$fixture.semiMajorAxis = -3138048.4847702244
$fixture.eccentricity = 6.299658753649153
$fixture.meanAnomalyAtEpoch = 49.23323812405482
$fixture.epoch = 2392310643.5782814
$expected = 2392377972.8237185
$crossing = 0.0
if (-not [SoiEscapeTest]::Find($fixture, $sun, 2396458917, 0.02, [ref]$crossing)) { throw 'Advantage exit was not detected' }
if ([Math]::Abs($crossing - $expected) -gt 60) { throw "Advantage exit differs from baseline: $crossing" }
Write-Output "PASS Advantage exit within 60 seconds: $crossing"
if ([SoiEscapeTest]::Find($fixture, $sun, ($expected - 3600), 0.02, [ref]$crossing)) { throw 'Future exit was treated as stale' }
if ([SoiEscapeTest]::Find($fixture, $earth, 2396458917, 0.02, [ref]$crossing)) { throw 'Non-parent destination was accepted' }
$fixture.eccentricity = 0.5
if ([SoiEscapeTest]::Find($fixture, $sun, 2396458917, 0.02, [ref]$crossing)) { throw 'Elliptical orbit was treated as a supported escape' }
$fixture.eccentricity = 6.299658753649153
if ([SoiEscapeTest]::Find($fixture, $sun, ([double]::NaN), 0.02, [ref]$crossing)) { throw 'Invalid time was accepted' }
Write-Output 'PASS future, wrong-body, unsupported orbit, and invalid-time fallbacks'

[Planetarium]::UniversalTime = 2396458917
[LmpClient.MainSystem]::NetworkState = [LmpCommon.Enums.ClientState]::Connected
$driver = [OrbitDriver]::new()
$driver.orbit = $fixture
$driver.vessel = [Vessel]::new()
$driver.vessel.packed = $true
if ([SoiEscapeTest]::Transition($driver, $fixture, $sun)) { throw 'Missed escape did not replace the stock transition' }
if ($fixture.referenceBody -ne $sun -or [Math]::Abs($fixture.epoch - $expected) -gt 60) { throw 'Transition was not applied at the historical crossing' }
Write-Output 'PASS packed connected vessel transitions at historical crossing'
$fixture.referenceBody = $earth
$fixture.epoch = 2392310643.5782814
$driver.vessel.packed = $false
if (-not [SoiEscapeTest]::Transition($driver, $fixture, $sun) -or $fixture.referenceBody -ne $earth) { throw 'Unpacked vessel did not retain stock handling' }
$driver.vessel.packed = $true
[LmpClient.MainSystem]::NetworkState = [LmpCommon.Enums.ClientState]::Disconnected
if (-not [SoiEscapeTest]::Transition($driver, $fixture, $sun) -or $fixture.referenceBody -ne $earth) { throw 'Disconnected vessel did not retain stock handling' }
Write-Output 'PASS unpacked and disconnected stock fallbacks'