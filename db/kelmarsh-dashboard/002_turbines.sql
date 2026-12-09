CREATE TABLE turbines (
  turbine_id        smallint      PRIMARY KEY CHECK (turbine_id > 0),
  title             text          NOT NULL UNIQUE,
  alt_title         text          NOT NULL UNIQUE,
  serial_number     text          NOT NULL UNIQUE,
  manufacturer      text          NOT NULL,
  model             text          NOT NULL,
  rated_power_kw    integer       NOT NULL CHECK (rated_power_kw > 0),
  hub_height_m      numeric(4,1)  NOT NULL CHECK (hub_height_m > 0),
  rotor_diameter_m  numeric(4,1)  NOT NULL CHECK (rotor_diameter_m > 0),
  latitude          numeric(8,6)  NOT NULL CHECK (latitude  BETWEEN -90  AND 90),
  longitude         numeric(9,6)  NOT NULL CHECK (longitude BETWEEN -180 AND 180),
  elevation_m       numeric(6,3),
  country           text          NOT NULL,
  commissioned_on   date          NOT NULL
);