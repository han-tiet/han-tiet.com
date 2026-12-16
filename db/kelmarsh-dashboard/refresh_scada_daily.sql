-- Rebuilds scada_daily from scada_10min. Safe to run any number of times:
-- each (turbine_id, day) row is inserted or, if it exists, overwritten.
-- Not numbered, because it changes data, not the schema; load_data.sh runs it.
INSERT INTO scada_daily (
  turbine_id, day, potential_energy, wind_speed_cubed_sum,
  sample_count, energy_export, energy_import,
  lost_production_total, lost_production_to_downtime, lost_production_to_performance,
  wind_speed_avg, data_availability_avg
)
SELECT
  turbine_id,
  -- TODO(human): three expressions, in this order:
  --   1. the UTC calendar day of ts
  (ts AT TIME ZONE 'UTC')::date,
  --   2. potential energy for the day in kWh, from potential_power_default (kW)
  sum(potential_power_default) / 6,
  --   3. the day's sum of wind_speed cubed, in double precision
  sum(wind_speed::double precision ^ 3),
  -- sum() and avg() below skip NULLs and return NULL when every value is NULL.
  count(*),
  sum(energy_export),
  sum(energy_import),
  sum(lost_production_total),
  sum(lost_production_to_downtime),
  sum(lost_production_to_performance),
  avg(wind_speed),
  avg(data_availability)
FROM scada_10min
GROUP BY 1, 2 -- turbine_id and the day: the first two SELECT expressions
ON CONFLICT (turbine_id, day) DO UPDATE SET
  potential_energy               = EXCLUDED.potential_energy,
  wind_speed_cubed_sum           = EXCLUDED.wind_speed_cubed_sum,
  sample_count                   = EXCLUDED.sample_count,
  energy_export                  = EXCLUDED.energy_export,
  energy_import                  = EXCLUDED.energy_import,
  lost_production_total          = EXCLUDED.lost_production_total,
  lost_production_to_downtime    = EXCLUDED.lost_production_to_downtime,
  lost_production_to_performance = EXCLUDED.lost_production_to_performance,
  wind_speed_avg                 = EXCLUDED.wind_speed_avg,
  data_availability_avg          = EXCLUDED.data_availability_avg;
