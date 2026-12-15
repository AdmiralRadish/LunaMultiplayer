using LmpClient.Systems.Warp;
using System;

namespace LmpClient.Diagnostics
{
    internal static class SoiTimeSyncDiagnostics
    {
        private const int MaxLines = 200;
        private static readonly Guid SelectedVessel = ReadSelectedVessel();
        private static int _lineCount;

        private static Guid ReadSelectedVessel()
        {
            try
            {
                return Guid.TryParse(Environment.GetEnvironmentVariable("LMP_SOI_DIAGNOSTIC_VESSEL"), out var vesselId)
                    ? vesselId : Guid.Empty;
            }
            catch
            {
                return Guid.Empty;
            }
        }

        public static void Trace(Vessel vessel, double targetTime, string stage, string context = "time-sync:local-unloaded-update")
        {
            if (SelectedVessel == Guid.Empty || vessel == null || vessel.id != SelectedVessel || _lineCount >= MaxLines)
                return;

            try
            {
                var orbit = vessel.orbit;
                var body = orbit?.referenceBody;
                var position = orbit?.pos;
                var velocity = orbit?.vel;
                var message = FormattableString.Invariant($"[LMP][SOI-TRACE] stage={stage} vessel={vessel.id} ut={Planetarium.GetUniversalTime():R} target={targetTime:R} ") +
                    FormattableString.Invariant($"subspace={WarpSystem.Singleton.CurrentSubspace} context={context} loaded={vessel.loaded} packed={vessel.packed} ") +
                    FormattableString.Invariant($"situation={vessel.situation} mainBody={vessel.mainBody?.bodyName} referenceBody={body?.bodyName} ") +
                    FormattableString.Invariant($"referenceIndex={body?.flightGlobalsIndex} soi={body?.sphereOfInfluence:R} cachedRadius={position?.magnitude:R} ") +
                    FormattableString.Invariant($"epoch={orbit?.epoch:R} lastUT={vessel.protoVessel?.lastUT:R} sma={orbit?.semiMajorAxis:R} ecc={orbit?.eccentricity:R} ") +
                    FormattableString.Invariant($"inc={orbit?.inclination:R} lan={orbit?.LAN:R} lpe={orbit?.argumentOfPeriapsis:R} mna={orbit?.meanAnomalyAtEpoch:R} ") +
                    FormattableString.Invariant($"cachedPos=({position?.x:R},{position?.y:R},{position?.z:R}) cachedVel=({velocity?.x:R},{velocity?.y:R},{velocity?.z:R})");
                _lineCount++;
                LunaLog.Log(message);
            }
            catch
            {
            }
        }
    }
}