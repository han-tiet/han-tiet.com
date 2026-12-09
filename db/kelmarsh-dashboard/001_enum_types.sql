-- Event status, declared from least to most severe.
CREATE TYPE status_type AS ENUM (
  'Informational',
  'Communication',
  'Warning',
  'Stop'
);

-- IEC 61400-26 availability category of a status event.
CREATE TYPE iec_category AS ENUM (
  'Full Performance',
  'Technical Standby',
  'Out of Environmental Specification',
  'Out of Electrical Specification',
  'Requested Shutdown',
  'Scheduled Maintenance',
  'Forced outage'
);