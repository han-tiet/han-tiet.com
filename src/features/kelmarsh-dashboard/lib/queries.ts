import "server-only";
import { unstable_cache } from "next/cache";
import prisma from "./db";
import { capacityFactor, HOURS_PER_SAMPLE, windEnergyKwh } from "./metrics";

// Part of every cache key. Change it after reloading data and redeploy, so
// no old results are served.
const DATA_VERSION = "2017-2020-v1";

/** Cache a query until the "kelmarsh" tag is revalidated or DATA_VERSION changes. */
function cached<Args extends unknown[], Result>(
  name: string,
  query: (...args: Args) => Promise<Result>,
) {
  return unstable_cache(query, ["kelmarsh", DATA_VERSION, name], {
    revalidate: false,
    tags: ["kelmarsh"],
  });
}

/** Inclusive filter on a `date` column, from "YYYY-MM-DD" strings. */
function dayFilter(from: string, to: string) {
  return {
    gte: new Date(`${from}T00:00:00Z`),
    lte: new Date(`${to}T00:00:00Z`),
  };
}

export const getTurbines = cached("turbines", async () => {
  const rows = await prisma.turbines.findMany({
    select: {
      turbine_id: true,
      title: true,
      rated_power_kw: true,
      rotor_diameter_m: true,
      latitude: true,
      longitude: true,
    },
    orderBy: { turbine_id: "asc" },
  });
  return rows.map((t) => ({
    id: t.turbine_id,
    title: t.title,
    ratedPowerKw: t.rated_power_kw,
    rotorDiameterM: t.rotor_diameter_m.toNumber(), // numeric → Decimal → number
    latitude: t.latitude.toNumber(),
    longitude: t.longitude.toNumber(),
  }));
});

type Turbine = Awaited<ReturnType<typeof getTurbines>>[number];

/** The dashboard's metrics for one turbine, from its summed daily rows. */
function summariseTurbine(
  turbine: Turbine,
  sums: {
    sample_count: number | null;
    energy_export: number | null;
    energy_import: number | null;
    wind_speed_cubed_sum: number | null;
    lost_production_total: number | null;
    lost_production_to_downtime: number | null;
    lost_production_to_performance: number | null;
  },
  avgWindSpeed: number | null,
) {
  const hours = (sums.sample_count ?? 0) * HOURS_PER_SAMPLE;
  const energyKwh = sums.energy_export ?? 0;
  const windKwh = windEnergyKwh(
    sums.wind_speed_cubed_sum ?? 0,
    turbine.rotorDiameterM,
  );
  return {
    turbineId: turbine.id,
    title: turbine.title,
    ratedEnergyKwh: turbine.ratedPowerKw * hours,
    hours,
    energyKwh,
    netEnergyKwh: energyKwh - (sums.energy_import ?? 0),
    avgPowerKw: hours > 0 ? energyKwh / hours : null,
    avgWindSpeed,
    capacityFactor: capacityFactor(energyKwh, turbine.ratedPowerKw * hours),
    windEnergyKwh: windKwh,
    windCapture: windKwh > 0 ? energyKwh / windKwh : null,
    lostTotalKwh: sums.lost_production_total ?? 0,
    lostDowntimeKwh: sums.lost_production_to_downtime ?? 0,
    lostPerformanceKwh: sums.lost_production_to_performance ?? 0,
  };
}
type TurbineSummary = ReturnType<typeof summariseTurbine>;

const total = (rows: TurbineSummary[], pick: (r: TurbineSummary) => number) =>
  rows.reduce((sum, r) => sum + pick(r), 0);

/** Farm totals: add energies up, then divide, rather than averaging ratios. */
function summariseFarm(rows: TurbineSummary[]) {
  const energyKwh = total(rows, (r) => r.energyKwh);
  const windKwh = total(rows, (r) => r.windEnergyKwh);
  const hours = rows[0]?.hours ?? 0; // every turbine covers the same days
  const speeds = rows
    .map((r) => r.avgWindSpeed)
    .filter((v): v is number => v !== null);
  return {
    energyKwh,
    netEnergyKwh: total(rows, (r) => r.netEnergyKwh),
    avgPowerKw: hours > 0 ? energyKwh / hours : null,
    avgWindSpeed: speeds.length
      ? speeds.reduce((a, b) => a + b, 0) / speeds.length
      : null,
    capacityFactor: capacityFactor(
      energyKwh,
      total(rows, (r) => r.ratedEnergyKwh),
    ),
    windCapture: windKwh > 0 ? energyKwh / windKwh : null,
    lostTotalKwh: total(rows, (r) => r.lostTotalKwh),
    lostDowntimeKwh: total(rows, (r) => r.lostDowntimeKwh),
    lostPerformanceKwh: total(rows, (r) => r.lostPerformanceKwh),
  };
}

export const getPeriodSummary = cached(
  "summary",
  async (from: string, to: string) => {
    const [turbines, groups] = await Promise.all([
      getTurbines(),
      prisma.scada_daily.groupBy({
        by: ["turbine_id"],
        where: { day: dayFilter(from, to) },
        _sum: {
          sample_count: true,
          energy_export: true,
          energy_import: true,
          wind_speed_cubed_sum: true,
          lost_production_total: true,
          lost_production_to_downtime: true,
          lost_production_to_performance: true,
        },
        _avg: { wind_speed_avg: true },
        orderBy: { turbine_id: "asc" },
      }),
    ]);
    const perTurbine = groups.map((g) =>
      summariseTurbine(
        turbines.find((t) => t.id === g.turbine_id)!,
        g._sum,
        g._avg.wind_speed_avg,
      ),
    );
    return { perTurbine, farm: summariseFarm(perTurbine) };
  },
);

export const getFarmDailySeries = cached(
  "farm-daily",
  async (from: string, to: string) => {
    const days = await prisma.scada_daily.groupBy({
      by: ["day"],
      where: { day: dayFilter(from, to) },
      _sum: { energy_export: true },
      _avg: { wind_speed_avg: true },
      orderBy: { day: "asc" },
    });
    return days.map((d) => ({
      day: d.day.toISOString().slice(0, 10), // string, not Date: the cache stores JSON
      energyMwh:
        d._sum.energy_export === null ? null : d._sum.energy_export / 1000,
      windSpeed: d._avg.wind_speed_avg,
    }));
  },
);

/** 10-minute power for one turbine, for a detail chart. At most 31 days. */
export const getPowerSeries = cached(
  "power-10min",
  async (turbineId: number, from: string, to: string) => {
    const end = new Date(Date.parse(`${to}T00:00:00Z`) + 86_400_000); // day after `to`
    const rows = await prisma.scada_10min.findMany({
      where: {
        turbine_id: turbineId,
        ts: { gte: new Date(`${from}T00:00:00Z`), lt: end },
      },
      select: {
        ts: true,
        power: true,
        potential_power_default: true,
        wind_speed: true,
      },
      orderBy: { ts: "asc" },
      take: 31 * 144,
    });
    return rows.map((r) => ({
      ts: r.ts.toISOString(),
      powerKw: r.power,
      potentialKw: r.potential_power_default,
      windSpeed: r.wind_speed,
    }));
  },
);
