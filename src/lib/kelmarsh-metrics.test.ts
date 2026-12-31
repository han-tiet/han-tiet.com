import { describe, expect, it } from "vitest";
import {
  capacityFactor,
  windEnergyKwh,
} from "@/features/kelmarsh-dashboard/lib/metrics";

describe("capacityFactor", () => {
  it("matches Turbine 1 for 2017", () => {
    expect(capacityFactor(5_602_840, 2050 * 8760)).toBeCloseTo(0.312, 3);
  });
  it("is null for a period with no hours", () => {
    expect(capacityFactor(0, 0)).toBeNull();
  });
});

describe("windEnergyKwh", () => {
  it("is 678.6 kWh for one 10-minute row at 10 m/s on a 92 m rotor", () => {
    // ½ × 1.225 × π × 46² × 10³ W = 4,071.7 kW, for 1/6 h
    expect(windEnergyKwh(10 ** 3, 92)).toBeCloseTo(678.6, 1);
  });
});
