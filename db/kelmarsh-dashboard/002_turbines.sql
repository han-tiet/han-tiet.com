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

INSERT INTO turbines (
  turbine_id, title, alt_title, serial_number, manufacturer, model, 
  rated_power_kw, hub_height_m, rotor_diameter_m, latitude, longitude, 
  elevation_m, country, commissioned_on
)

VALUES 
  (1,	'Kelmarsh 1',	'KWF1',	'SEN 93420',	'Senvion',	'MM92',	2050,	
78.5,	92,	52.400604, -0.947133, 145.598, 'UK', '2016-04-15'),
  (2, 'Kelmarsh 2', 'KWF2', 'SEN 93421', 'Senvion', 'MM92', 2050, 
78.5, 92, 52.402551, -0.949527, 156.577, 'UK', '2016-04-15'),
  (3, 'Kelmarsh 3', 'KWF3', 'SEN 93422', 'Senvion', 'MM92', 2050,
68.5, 92, 52.403834, -0.94419, 153.477, 'UK', '2016-04-15'),
  (4, 'Kelmarsh 4', 'KWF4', 'SEN 93423', 'Senvion', 'MM92', 2050,
78.5, 92, 52.398781, -0.94115, 146.313, 'UK', '2016-04-15'),
  (5, 'Kelmarsh 5', 'KWF5', 'SEN 93424', 'Senvion', 'MM92', 2050,
78.5, 92, 52.402308, -0.940537, 142.901, 'UK', '2016-04-15'),
  (6, 'Kelmarsh 6', 'KWF6', 'SEN 93425', 'Senvion', 'MM92', 2050,
68.5, 92, 52.400687, -0.936093, 135.039, 'UK', '2016-04-15');


