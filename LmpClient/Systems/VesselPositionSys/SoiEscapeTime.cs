using System;

namespace LmpClient.Systems.VesselPositionSys
{
    internal static class SoiEscapeTime
    {
        public static bool TryFind(Orbit orbit, CelestialBody destination, double currentTime, double fixedStep, out double crossingTime)
        {
            crossingTime = 0;
            if (orbit == null || orbit.referenceBody == null || destination == null ||
                orbit.referenceBody.referenceBody != destination || orbit.eccentricity <= 1 ||
                double.IsNaN(orbit.eccentricity) || double.IsInfinity(orbit.eccentricity) ||
                double.IsNaN(currentTime) || double.IsInfinity(currentTime) || currentTime <= 0 ||
                double.IsNaN(fixedStep) || double.IsInfinity(fixedStep) || fixedStep < 0)
                return false;

            var radius = orbit.referenceBody.sphereOfInfluence;
            if (double.IsNaN(radius) || double.IsInfinity(radius) || radius <= 0)
                return false;

            var scratch = new Orbit(orbit);
            scratch.UpdateFromUT(currentTime);
            var anomaly = scratch.TrueAnomalyAtRadius(radius);
            var delta = scratch.GetDTforTrueAnomalyAtUT(anomaly, currentTime);
            var candidate = currentTime + delta;
            var sample = Math.Max(1.0, fixedStep);
            if (double.IsNaN(candidate) || double.IsInfinity(candidate) || candidate < sample ||
                candidate + sample >= currentTime)
                return false;

            var before = scratch.getRelativePositionAtUT(candidate - sample).magnitude;
            var at = scratch.getRelativePositionAtUT(candidate).magnitude;
            var after = scratch.getRelativePositionAtUT(candidate + sample).magnitude;
            if (!SoiCrossingValidator.IsValid(candidate - sample, currentTime, candidate,
                radius, at, before, after, true))
                return false;

            crossingTime = candidate;
            return true;
        }
    }
}