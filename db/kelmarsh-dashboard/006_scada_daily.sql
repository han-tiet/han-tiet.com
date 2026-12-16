-- Daily rollup per turbine (UTC days). It is a table rather than a
-- materialized view so Prisma can introspect it; refresh_scada_daily.sql
-- rebuilds its rows from scada_10min after each load.
CREATE TABLE scada_daily (
  turbine_id                      smallint  NOT NULL
                                  REFERENCES turbines (turbine_id) ON DELETE RESTRICT,
  day                             date      NOT NULL,
  -- Number of scada_10min rows that day; 144 is a complete day.
  sample_count                    smallint  NOT NULL CHECK (sample_count BETWEEN 1 AND 144),
  -- Sums in kWh. NULL when every reading that day was missing, so "no data"
  -- stays distinct from zero output.
  energy_export                   real,
  energy_import                   real,
  potential_energy                real,
  lost_production_total           real,
  lost_production_to_downtime     real,
  lost_production_to_performance  real,
  wind_speed_avg                  real,
  -- Sums of cubes reach ~10^6, beyond real's 6 significant digits.
  wind_speed_cubed_sum            double precision,
  data_availability_avg           real      CHECK (data_availability_avg BETWEEN 0 AND 1),
  PRIMARY KEY (turbine_id, day)
);
