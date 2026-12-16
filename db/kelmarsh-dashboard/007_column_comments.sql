-- Descriptions stored in the database itself, shown by psql's \d+ and by
-- database GUIs. Units go here because the column names leave them out.

COMMENT ON TABLE turbines IS 'One row per turbine, from Kelmarsh_WT_static.csv.';
COMMENT ON COLUMN turbines.turbine_id IS 'Turbine number (Kelmarsh 1 -> 1), matching the data file names.';
COMMENT ON COLUMN turbines.serial_number IS 'Manufacturer serial, the "Identity" column of the source file.';
COMMENT ON COLUMN turbines.commissioned_on IS 'Commercial operations date.';

COMMENT ON TABLE scada_10min IS 'One row per turbine per 10-minute interval, from Turbine_Data_Kelmarsh_*.csv. NULL = missing reading.';
COMMENT ON COLUMN scada_10min.ts IS 'Start of the 10-minute interval, UTC.';
COMMENT ON COLUMN scada_10min.wind_speed IS 'Mean wind speed, m/s.';
COMMENT ON COLUMN scada_10min.power IS 'Mean active power, kW. Slightly negative while idle.';
COMMENT ON COLUMN scada_10min.energy_export IS 'Energy exported during the interval, kWh.';
COMMENT ON COLUMN scada_10min.energy_import IS 'Energy imported during the interval, kWh.';
COMMENT ON COLUMN scada_10min.data_availability IS 'Fraction of the interval with valid data, 0 to 1.';
COMMENT ON COLUMN scada_10min.potential_power_default IS 'Potential power from the default power curve, kW.';
COMMENT ON COLUMN scada_10min.lost_production_total IS 'Lost production, kWh.';
COMMENT ON COLUMN scada_10min.lost_production_to_downtime IS 'Lost production while stopped, kWh.';
COMMENT ON COLUMN scada_10min.lost_production_to_performance IS 'Lost production while underperforming, kWh. Negative when above the power curve.';

COMMENT ON TABLE status_codes IS 'Status code lookup, one message per code.';
COMMENT ON TABLE status_events IS 'Alarms, stops and notices, from Status_Kelmarsh_*.csv.';
COMMENT ON COLUMN status_events.end_ts IS 'NULL when the file gives no end ("-"): one-off state changes such as System OK, or events still running.';
COMMENT ON COLUMN status_events.duration_seconds IS 'Generated: end_ts - start_ts in seconds. Read-only.';

COMMENT ON TABLE signals IS 'Label, unit and display order for each scada_10min measurement column.';
COMMENT ON COLUMN signals.key IS 'The scada_10min column name.';

COMMENT ON TABLE scada_daily IS 'Daily rollup of scada_10min per turbine (UTC days), rebuilt by refresh_scada_daily.sql.';
COMMENT ON COLUMN scada_daily.sample_count IS 'scada_10min rows that day; 144 = complete.';
COMMENT ON COLUMN scada_daily.potential_energy IS 'Sum of potential_power_default / 6, kWh.';
COMMENT ON COLUMN scada_daily.wind_speed_cubed_sum IS 'Sum of wind_speed^3 per row, for wind energy (m/s)^3.';
COMMENT ON COLUMN scada_daily.data_availability_avg IS 'Mean data availability, 0 to 1.';
