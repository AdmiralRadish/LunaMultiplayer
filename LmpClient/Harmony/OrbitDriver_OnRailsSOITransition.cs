using HarmonyLib;
using LmpClient.Diagnostics;
using LmpClient.Systems.VesselPositionSys;
using LmpCommon.Enums;
using System;

namespace LmpClient.Harmony
{
    [HarmonyPatch(typeof(OrbitDriver), nameof(OrbitDriver.OnRailsSOITransition))]
    internal static class OrbitDriver_OnRailsSOITransition
    {
        [HarmonyPrefix]
        private static bool Prefix(OrbitDriver __instance, Orbit ownOrbit, CelestialBody to)
        {
            SoiTimeSyncDiagnostics.Trace(__instance.vessel, double.NaN, "before-transition", to?.bodyName);
            if (MainSystem.NetworkState < ClientState.Connected || __instance.vessel == null || !__instance.vessel.packed ||
                ownOrbit == null || ownOrbit != __instance.orbit || ownOrbit.referenceBody != __instance.referenceBody)
                return true;

            double crossingTime;
            try
            {
                if (!SoiEscapeTime.TryFind(ownOrbit, to, Planetarium.GetUniversalTime(), TimeWarp.fixedDeltaTime, out crossingTime))
                    return true;

                var candidate = new Orbit();
                candidate.UpdateFromOrbitAtUT(ownOrbit, crossingTime, to);
                if (candidate.referenceBody != to || double.IsNaN(candidate.semiMajorAxis) ||
                    double.IsInfinity(candidate.semiMajorAxis) || double.IsNaN(candidate.eccentricity) ||
                    double.IsInfinity(candidate.eccentricity))
                    return true;
            }
            catch (Exception exception)
            {
                LunaLog.LogWarning($"[LMP]: Could not resolve missed SOI exit for {__instance.vessel.id}: {exception.Message}");
                return true;
            }

            ownOrbit.UpdateFromOrbitAtUT(ownOrbit, crossingTime, to);
            if (ownOrbit.referenceBody != to)
                return true;

            LunaLog.Log($"[LMP]: Replayed missed SOI exit for {__instance.vessel.id} at UT {crossingTime:R}.");
            return false;
        }

        [HarmonyPostfix]
        private static void Postfix(OrbitDriver __instance, CelestialBody to)
        {
            SoiTimeSyncDiagnostics.Trace(__instance.vessel, double.NaN, "after-transition", to?.bodyName);
        }
    }
}