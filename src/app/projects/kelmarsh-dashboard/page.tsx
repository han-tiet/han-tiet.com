import { Box, Paper, Typography } from "@mui/material";
import FarmDailyChart from "@/features/kelmarsh-dashboard/components/FarmDailyChart";
import {
  getFarmDailySeries,
  getPeriodSummary,
} from "@/features/kelmarsh-dashboard/lib/queries";

const FIRST_DAY = "2017-01-01";
const LAST_DAY = "2017-12-31";

/** Accept only YYYY-MM-DD within the loaded year; otherwise use the fallback. */
function parseDay(value: string | undefined, fallback: string) {
  const valid =
    value &&
    /^\d{4}-\d{2}-\d{2}$/.test(value) &&
    value >= FIRST_DAY &&
    value <= LAST_DAY;
  return valid ? value : fallback;
}

const mwh = (kwh: number) =>
  `${(kwh / 1000).toLocaleString("en-GB", { maximumFractionDigits: 0 })} MWh`;
const percent = (ratio: number | null) =>
  ratio === null ? "–" : `${(ratio * 100).toFixed(1)}%`;

export default async function KelmarshDashboard({
  searchParams,
}: {
  searchParams: Promise<{ from?: string; to?: string }>;
}) {
  const params = await searchParams;
  const from = parseDay(params.from, FIRST_DAY);
  const requestedTo = parseDay(params.to, LAST_DAY);
  const to = requestedTo < from ? from : requestedTo;

  const [{ farm }, days] = await Promise.all([
    getPeriodSummary(from, to),
    getFarmDailySeries(from, to),
  ]);

  const tiles = [
    {
      label: "Average power",
      value:
        farm.avgPowerKw === null
          ? "–"
          : `${Math.round(farm.avgPowerKw).toLocaleString("en-GB")} kW`,
    },
    { label: "Energy output", value: mwh(farm.energyKwh) },
    {
      label: "Average wind speed",
      value:
        farm.avgWindSpeed === null
          ? "–"
          : `${farm.avgWindSpeed.toFixed(2)} m/s`,
    },
    { label: "Capacity factor", value: percent(farm.capacityFactor) },
    {
      label: "Lost production",
      value: mwh(farm.lostTotalKwh),
      detail: `Downtime ${mwh(farm.lostDowntimeKwh)} · Performance ${mwh(farm.lostPerformanceKwh)}`,
    },
    { label: "Wind energy captured", value: percent(farm.windCapture) },
  ];

  return (
    <Box component="main" sx={{ p: 2, maxWidth: 1200, mx: "auto" }}>
      <Typography variant="h4" component="h1">
        Kelmarsh wind farm
      </Typography>
      <Typography color="text.secondary">
        {from} to {to}
      </Typography>
      <Box
        sx={{
          display: "grid",
          gap: 2,
          my: 2,
          gridTemplateColumns: "repeat(auto-fill, minmax(180px, 1fr))",
        }}
      >
        {tiles.map((tile) => (
          <Paper key={tile.label} sx={{ p: 2 }}>
            <Typography variant="body2" color="text.secondary">
              {tile.label}
            </Typography>
            <Typography variant="h5">{tile.value}</Typography>
            {tile.detail && (
              <Typography variant="caption">{tile.detail}</Typography>
            )}
          </Paper>
        ))}
      </Box>
      <FarmDailyChart days={days} />
    </Box>
  );
}
