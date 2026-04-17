-- =====================================================================
-- DASHBOARD VIEWS - DuckDB star schema (ported from dashboard_views.sql)
-- =====================================================================
-- Key differences vs the Postgres version:
--   - MATERIALIZED VIEW → CREATE OR REPLACE TABLE (DuckDB persists tables
--     in the .duckdb file so this is equivalent for our needs)
--   - Regular VIEWs stay as VIEWs (cheap, reshape-only)
--   - TO_CHAR → strftime with DuckDB format codes
--   - qualifying q1/q2/q3 are now VARCHAR ('1:26.572' format),
--     converted to milliseconds in fact_qualifying
-- =====================================================================


-- ---------------------------------------------------------------------
-- DIMENSION TABLES (regular views - cheap reshapes)
-- ---------------------------------------------------------------------

CREATE OR REPLACE VIEW dim_driver AS
SELECT
    d.driverid                                         AS driver_key,
    d.driverref,
    d.code                                             AS driver_code,
    d.forename                                         AS first_name,
    d.surname                                          AS last_name,
    d.forename || ' ' || d.surname                     AS driver_name,
    d.nationality                                      AS driver_nationality,
    d.dob                                              AS date_of_birth,
    CAST(EXTRACT(YEAR FROM AGE(CURRENT_DATE, d.dob)) AS INTEGER) AS current_age,
    MIN(ra.year)                                       AS career_start_year,
    MAX(ra.year)                                       AS career_end_year,
    CASE WHEN MAX(ra.year) >= EXTRACT(YEAR FROM CURRENT_DATE) - 1
         THEN 'Active' ELSE 'Retired' END              AS driver_status
FROM drivers d
LEFT JOIN results r  ON r.driverid = d.driverid
LEFT JOIN races   ra ON ra.raceid  = r.raceid
GROUP BY d.driverid, d.driverref, d.code, d.forename, d.surname,
         d.nationality, d.dob;


CREATE OR REPLACE VIEW dim_constructor AS
SELECT
    c.constructorid   AS constructor_key,
    c.constructorref,
    c.name            AS constructor_name,
    c.nationality     AS constructor_nationality
FROM constructors c;


CREATE OR REPLACE VIEW dim_circuit AS
SELECT
    c.circuitid   AS circuit_key,
    c.circuitref,
    c.name        AS circuit_name,
    c.location    AS circuit_location,
    c.country     AS circuit_country
FROM circuits c;


CREATE OR REPLACE VIEW dim_race AS
SELECT
    ra.raceid                               AS race_key,
    ra.year                                 AS season,
    ra.round                                AS round_number,
    ra.date                                 AS race_date,
    ra.circuitid                            AS circuit_key,
    c.name                                  AS circuit_name,
    c.country                               AS circuit_country,
    ra.year::VARCHAR || ' R'
        || LPAD(ra.round::VARCHAR, 2, '0')
        || ' - ' || c.name                  AS race_label,
    CAST(ra.year / 10 AS INTEGER) * 10      AS decade
FROM races ra
JOIN circuits c ON c.circuitid = ra.circuitid;


CREATE OR REPLACE VIEW dim_status AS
SELECT
    s.statusid  AS status_key,
    s.status    AS status_detail,
    CASE
        WHEN s.status = 'Finished'         THEN 'Finished'
        WHEN s.status LIKE '+%'            THEN 'Lapped'
        WHEN s.status IN ('Accident','Collision','Spun off',
                          'Disqualified','Collision damage',
                          'Damage')        THEN 'Accident / Disq.'
        WHEN s.status IN ('Retired','Did not qualify','Not classified',
                          'Did not prequalify','Withdrew','Excluded',
                          '107% Rule')     THEN 'Did not start / finish'
        ELSE 'Mechanical'
    END AS status_category
FROM status s;


-- dim_date: persisted as a table so Power BI has a fast Date dimension.
CREATE OR REPLACE TABLE dim_date AS
WITH bounds AS (
    SELECT MIN(date) AS min_d, MAX(date) AS max_d FROM races
)
SELECT
    d                                            AS date_key,
    CAST(EXTRACT(YEAR    FROM d) AS INTEGER)     AS year,
    CAST(EXTRACT(QUARTER FROM d) AS INTEGER)     AS quarter,
    CAST(EXTRACT(MONTH   FROM d) AS INTEGER)     AS month_number,
    strftime(d, '%b')                            AS month_short,
    strftime(d, '%B')                            AS month_name,
    CAST(EXTRACT(WEEK    FROM d) AS INTEGER)     AS iso_week,
    CAST(EXTRACT(DAY     FROM d) AS INTEGER)     AS day_of_month,
    CAST(EXTRACT(ISODOW  FROM d) AS INTEGER)     AS day_of_week,
    strftime(d, '%a')                            AS day_short
FROM (
    SELECT UNNEST(generate_series(
        (SELECT min_d FROM bounds),
        (SELECT max_d FROM bounds),
        INTERVAL 1 DAY
    )) AS d
);


-- ---------------------------------------------------------------------
-- FACT TABLES (views - Power BI will cache on import)
-- ---------------------------------------------------------------------

CREATE OR REPLACE VIEW fact_results AS
SELECT
    r.resultid                  AS result_key,
    r.raceid                    AS race_key,
    r.driverid                  AS driver_key,
    r.constructorid             AS constructor_key,
    r.statusid                  AS status_key,
    ra.date                     AS race_date,
    ra.year                     AS season,
    r.grid                      AS grid_position,
    r.position                  AS finish_position,
    r.points                    AS points,
    r.laps                      AS laps_completed,
    r.fastestlap                AS fastest_lap_rank,
    CASE WHEN r.position = 1        THEN 1 ELSE 0 END AS is_win,
    CASE WHEN r.position <= 3       THEN 1 ELSE 0 END AS is_podium,
    CASE WHEN r.position <= 10      THEN 1 ELSE 0 END AS is_points_finish,
    CASE WHEN r.grid = 1            THEN 1 ELSE 0 END AS is_pole,
    CASE WHEN r.fastestlap = 1      THEN 1 ELSE 0 END AS is_fastest_lap,
    CASE WHEN r.position IS NULL    THEN 1 ELSE 0 END AS is_dnf,
    CASE WHEN r.grid > 0 AND r.position IS NOT NULL
         THEN r.grid - r.position   ELSE NULL END     AS places_gained
FROM results r
JOIN races ra ON ra.raceid = r.raceid;


-- Helper: convert a qualifying time string 'M:SS.mmm' to milliseconds.
-- DuckDB lets us inline this as a CASE expression instead of a macro.
CREATE OR REPLACE VIEW fact_qualifying AS
SELECT
    q.qualifyid                                  AS qualifying_key,
    q.raceid                                     AS race_key,
    q.driverid                                   AS driver_key,
    q.constructorid                              AS constructor_key,
    q.position                                   AS qualifying_position,
    CASE WHEN q.q1 IS NOT NULL AND q.q1 <> ''
         THEN CAST(split_part(q.q1, ':', 1) AS DOUBLE) * 60000
            + CAST(split_part(q.q1, ':', 2) AS DOUBLE) * 1000
    END                                          AS q1_ms,
    CASE WHEN q.q2 IS NOT NULL AND q.q2 <> ''
         THEN CAST(split_part(q.q2, ':', 1) AS DOUBLE) * 60000
            + CAST(split_part(q.q2, ':', 2) AS DOUBLE) * 1000
    END                                          AS q2_ms,
    CASE WHEN q.q3 IS NOT NULL AND q.q3 <> ''
         THEN CAST(split_part(q.q3, ':', 1) AS DOUBLE) * 60000
            + CAST(split_part(q.q3, ':', 2) AS DOUBLE) * 1000
    END                                          AS q3_ms
FROM qualifying q;


CREATE OR REPLACE VIEW fact_pit_stops AS
SELECT
    ps.raceid                                              AS race_key,
    ps.driverid                                            AS driver_key,
    r.constructorid                                        AS constructor_key,
    ps.stop                                                AS stop_number,
    ps.lap                                                 AS stop_lap,
    ps.milliseconds                                        AS stop_ms,
    ROUND(ps.milliseconds / 1000.0, 3)                     AS stop_seconds,
    CASE WHEN ps.milliseconds BETWEEN 15000 AND 40000
         THEN 1 ELSE 0 END                                 AS is_clean_stop
FROM pit_stops ps
JOIN results   r
  ON r.raceid   = ps.raceid
 AND r.driverid = ps.driverid;


CREATE OR REPLACE VIEW fact_lap_times AS
SELECT
    lt.raceid                                     AS race_key,
    lt.driverid                                   AS driver_key,
    lt.lap                                        AS lap_number,
    lt.position                                   AS lap_position,
    lt.milliseconds                               AS lap_ms,
    ROUND(lt.milliseconds / 1000.0, 3)            AS lap_seconds
FROM lap_times lt;


-- ---------------------------------------------------------------------
-- PRE-AGGREGATED TABLES (DuckDB's equivalent of materialised views)
-- ---------------------------------------------------------------------

CREATE OR REPLACE TABLE v_driver_career_summary AS
SELECT
    d.driverid                                              AS driver_key,
    d.forename || ' ' || d.surname                          AS driver_name,
    d.nationality                                           AS driver_nationality,
    COUNT(*)                                                AS races,
    COUNT(*) FILTER (WHERE r.position = 1)                  AS wins,
    COUNT(*) FILTER (WHERE r.position <= 3)                 AS podiums,
    COUNT(*) FILTER (WHERE r.grid = 1)                      AS poles,
    COUNT(*) FILTER (WHERE r.fastestlap = 1)                AS fastest_laps,
    ROUND(CAST(SUM(r.points) AS DOUBLE), 2)                 AS total_points,
    ROUND(100.0 * COUNT(*) FILTER (WHERE r.position = 1)
                / NULLIF(COUNT(*), 0), 2)                   AS win_rate_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE r.position <= 3)
                / NULLIF(COUNT(*), 0), 2)                   AS podium_rate_pct,
    MIN(ra.year)                                            AS career_start,
    MAX(ra.year)                                            AS career_end
FROM drivers d
LEFT JOIN results r  ON r.driverid = d.driverid
LEFT JOIN races   ra ON ra.raceid  = r.raceid
GROUP BY d.driverid, d.forename, d.surname, d.nationality;


CREATE OR REPLACE TABLE v_driver_season_summary AS
SELECT
    r.driverid                                       AS driver_key,
    ra.year                                          AS season,
    COUNT(*)                                         AS races,
    COUNT(*) FILTER (WHERE r.position = 1)           AS wins,
    COUNT(*) FILTER (WHERE r.position <= 3)          AS podiums,
    COUNT(*) FILTER (WHERE r.grid = 1)               AS poles,
    ROUND(CAST(SUM(r.points) AS DOUBLE), 2)          AS points,
    ROUND(CAST(AVG(r.position) AS DOUBLE), 2)        AS avg_finish,
    ROUND(CAST(AVG(r.grid) AS DOUBLE), 2)            AS avg_grid
FROM results r
JOIN races ra ON ra.raceid = r.raceid
GROUP BY r.driverid, ra.year;


CREATE OR REPLACE TABLE v_constructor_season_summary AS
WITH season_points AS (
    SELECT ra.year, cr.constructorid, SUM(cr.points) AS points
    FROM constructor_results cr
    JOIN races ra ON ra.raceid = cr.raceid
    GROUP BY ra.year, cr.constructorid
),
season_totals AS (
    SELECT year, SUM(points) AS total FROM season_points GROUP BY year
)
SELECT
    sp.constructorid                                                  AS constructor_key,
    sp.year                                                           AS season,
    sp.points                                                         AS points,
    ROUND(100.0 * sp.points / NULLIF(st.total, 0), 2)                 AS pct_of_season_points,
    RANK() OVER (PARTITION BY sp.year ORDER BY sp.points DESC)        AS constructor_rank
FROM season_points sp
JOIN season_totals st ON st.year = sp.year;


CREATE OR REPLACE TABLE v_circuit_summary AS
SELECT
    c.circuitid                                          AS circuit_key,
    c.name                                               AS circuit_name,
    c.country                                            AS circuit_country,
    COUNT(DISTINCT ra.raceid)                            AS races_hosted,
    MIN(ra.year)                                         AS first_year,
    MAX(ra.year)                                         AS last_year,
    COUNT(r.resultid)                                    AS total_entries,
    COUNT(*) FILTER (WHERE s.status <> 'Finished'
                       AND s.status NOT LIKE '+%')       AS dnf_count,
    ROUND(100.0 * COUNT(*) FILTER (WHERE s.status <> 'Finished'
                                     AND s.status NOT LIKE '+%')
                / NULLIF(COUNT(r.resultid), 0), 2)       AS dnf_pct
FROM circuits c
LEFT JOIN races   ra ON ra.circuitid = c.circuitid
LEFT JOIN results r  ON r.raceid     = ra.raceid
LEFT JOIN status  s  ON s.statusid   = r.statusid
GROUP BY c.circuitid, c.name, c.country;
