// Formulas for the dashboard metrics. No database access, so they can be
// unit-tested without a connection.

/** One scada row covers 10 minutes. */
export const HOURS_PER_SAMPLE = 1 / 6;

/** Sea-level standard air. */
export const AIR_DENSITY_KG_M3 = 1.225;

/** Energy produced ÷ energy at rated power for the same hours (0–1). */
export function capacityFactor(
  energyKwh: number,
  ratedEnergyKwh: number,
): number | null {
  return ratedEnergyKwh > 0 ? energyKwh / ratedEnergyKwh : null;
}

/**
 * Kinetic energy of the wind passing through the rotor, in kWh.
 * Each 10-minute row carries ½·ρ·A·v³ watts for 1/6 h, so the energy is
 * ½·ρ·A·Σv³·(1/6) Wh. That needs the sum of each row's v³ (scada_daily's
 * wind_speed_cubed_sum); the mean speed cubed would understate it by ~35%.
 */
export function windEnergyKwh(
  windSpeedCubedSum: number,
  rotorDiameterM: number,
  airDensity = AIR_DENSITY_KG_M3,
): number {
  const sweptAreaM2 = Math.PI * (rotorDiameterM / 2) ** 2;
  return (
    (0.5 * sweptAreaM2 * windSpeedCubedSum * airDensity * HOURS_PER_SAMPLE) /
    1000
  );
}
