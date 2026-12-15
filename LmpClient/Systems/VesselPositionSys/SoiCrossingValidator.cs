using System;

namespace LmpClient.Systems.VesselPositionSys
{
    public static class SoiCrossingValidator
    {
        public static bool IsValid(double startTime, double endTime, double crossingTime,
            double sphereRadius, double crossingDistance, double previousDistance,
            double followingDistance, bool outbound)
        {
            if (!IsFiniteNonNegative(startTime) || !IsFiniteNonNegative(endTime) ||
                !IsFiniteNonNegative(crossingTime) || !IsFinitePositive(sphereRadius) ||
                !IsFiniteNonNegative(crossingDistance) || !IsFiniteNonNegative(previousDistance) ||
                !IsFiniteNonNegative(followingDistance))
                return false;

            if (startTime >= endTime || crossingTime < startTime || crossingTime > endTime)
                return false;

            var tolerance = Math.Min(1000.0, Math.Max(1.0, sphereRadius * 1e-7));
            if (Math.Abs(crossingDistance - sphereRadius) > tolerance)
                return false;

            return outbound
                ? previousDistance < sphereRadius && followingDistance > sphereRadius
                : previousDistance > sphereRadius && followingDistance < sphereRadius;
        }

        private static bool IsFiniteNonNegative(double value)
        {
            return !double.IsNaN(value) && !double.IsInfinity(value) && value >= 0;
        }

        private static bool IsFinitePositive(double value)
        {
            return IsFiniteNonNegative(value) && value > 0;
        }
    }
}