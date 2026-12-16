-- UI metadata for each scada_10min measurement column: what to call it, its
-- unit, and where it sits in lists. Rows with a greenbyte_signal_id come from
-- Kelmarsh_WT_dataSignalMapping.csv; the rest are metrics Greenbyte computes,
-- titled as in the Turbine_Data_*.csv header.
CREATE TABLE signals (
  key                  text      PRIMARY KEY,
  greenbyte_signal_id  integer   UNIQUE,
  greenbyte_title      text      NOT NULL,
  manufacturer_title   text,
  label                text      NOT NULL,
  unit                 text,
  description          text,
  display_order        smallint  NOT NULL CHECK (display_order > 0)
);

INSERT INTO signals (
  key, greenbyte_signal_id, greenbyte_title, manufacturer_title,
  label, unit, description, display_order
)
VALUES
  ('wind_speed', 1, 'Wind speed', 'Wind speed',
   'Wind speed', 'm/s', 'Mean nacelle wind speed over the interval.', 1),
  -- The mapping file gives kWh for Power; it is a 10-minute mean in kW.
  ('power', 5, 'Power', 'Actual value of active power',
   'Power', 'kW', 'Mean active power. Slightly negative while idle.', 2),
  ('potential_power_default', NULL, 'Potential power default PC', NULL,
   'Potential power', 'kW', 'Power the turbine could have made at the measured wind speed, from the default power curve.', 3),
  ('energy_export', 4, 'Energy Export', 'Entire active energy generation',
   'Energy exported', 'kWh', 'Energy sent to the grid during the interval.', 4),
  ('energy_import', 90, 'Energy Import', 'Active energy demand',
   'Energy imported', 'kWh', 'Energy drawn from the grid during the interval.', 5),
  ('lost_production_total', NULL, 'Lost Production Total', NULL,
   'Lost production', 'kWh', 'Potential energy minus actual energy.', 6),
  ('lost_production_to_downtime', NULL, 'Lost Production to Downtime', NULL,
   'Lost to downtime', 'kWh', 'Share of lost production while the turbine was stopped.', 7),
  ('lost_production_to_performance', NULL, 'Lost Production to Performance', NULL,
   'Lost to performance', 'kWh', 'Share of lost production while running below the power curve. Negative when above it.', 8),
  ('data_availability', NULL, 'Data Availability', NULL,
   'Data availability', NULL, 'Fraction of the interval with valid data, from 0 to 1.', 9);
