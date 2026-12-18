"use client";

import { LineChart } from "@mui/x-charts/LineChart";

type Day = { day: string; energyMwh: number | null; windSpeed: number | null };

export default function FarmDailyChart({ days }: { days: Day[] }) {
  return (
    <LineChart
      height={320}
      xAxis={[
        {
          scaleType: "time",
          data: days.map((d) => new Date(`${d.day}T00:00:00Z`)),
        },
      ]}
      series={[
        {
          label: "Farm energy (MWh/day)",
          data: days.map((d) => d.energyMwh),
          showMark: false,
        },
      ]}
    />
  );
}
