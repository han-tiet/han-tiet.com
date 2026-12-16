CREATE TABLE scada_10min (
  turbine_id                      smallint     REFERENCES turbines (turbine_id) ON DELETE RESTRICT,
  --- ts is start of the 10-minute interval, UTC.
  ts                              timestamptz  NOT NULL,
  wind_speed                      real         CHECK (wind_speed >= 0),
  --- power can be negative when the idle turbine draws power.
  power                           real,
  energy_export                   real         CHECK (energy_export >= 0),
  energy_import                   real         CHECK (energy_import >= 0),
  --- data_availability Fraction from 0 to 1, not a percentage.
  data_availability               real         CHECK (data_availability BETWEEN 0 AND 1),
  potential_power_default         real         CHECK (potential_power_default >= 0),
  lost_production_total           real,
  lost_production_to_downtime     real         CHECK (lost_production_to_downtime >= 0),
  --- lost_production_to_performance negative when the turbine beats its
  --- power curve.
  lost_production_to_performance  real,
  PRIMARY KEY(turbine_id, ts)
);
