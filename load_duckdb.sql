-- =====================================================================
-- F1 DATABASE - DuckDB data load (ported from Postgres load.sql)
-- =====================================================================
-- DuckDB COPY syntax replaces psql's \copy. Order respects FK constraints.
-- Run from the project root directory so the relative paths resolve.
-- =====================================================================

COPY circuits              FROM 'cleaned_data/circuits.csv'              (HEADER, NULL '');
COPY constructors          FROM 'cleaned_data/constructors.csv'          (HEADER, NULL '');
COPY drivers               FROM 'cleaned_data/drivers.csv'               (HEADER, NULL '');
COPY status                FROM 'cleaned_data/status.csv'                (HEADER, NULL '');
COPY races                 FROM 'cleaned_data/races.csv'                 (HEADER, NULL '');
COPY constructor_results   FROM 'cleaned_data/constructor_results.csv'   (HEADER, NULL '');
COPY constructor_standings FROM 'cleaned_data/constructor_standings.csv' (HEADER, NULL '');
COPY driver_standings      FROM 'cleaned_data/driver_standings.csv'      (HEADER, NULL '');
COPY lap_times             FROM 'cleaned_data/lap_times.csv'             (HEADER, NULL '');
COPY pit_stops             FROM 'cleaned_data/pit_stops.csv'             (HEADER, NULL '');
COPY qualifying            FROM 'cleaned_data/qualifying.csv'            (HEADER, NULL '');
COPY results               FROM 'cleaned_data/results.csv'               (HEADER, NULL '');
COPY sprint_results        FROM 'cleaned_data/sprint_results.csv'        (HEADER, NULL '');
