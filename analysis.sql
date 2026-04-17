-- =====================================================================
-- F1 ANALYTICS - analytical queries on the F1 database (1950–2024)
-- =====================================================================
-- Run after create.sql + load.sql have populated the schema.
-- Each query is standalone. Uses window functions, CTEs, and self-joins
-- to answer real analytical questions a motorsport analyst would ask.
-- =====================================================================


-- =====================================================================
-- SECTION 1 - DRIVER ANALYTICS
-- =====================================================================

-- Q1. Career totals per driver: races, wins, podiums, poles, points, win rate.
-- Shows the classic "who is the greatest" leaderboard.
WITH driver_career AS (
    SELECT
        d.driverid,
        d.forename || ' ' || d.surname               AS driver,
        d.nationality,
        COUNT(*)                                      AS races,
        COUNT(*) FILTER (WHERE r.position = 1)        AS wins,
        COUNT(*) FILTER (WHERE r.position <= 3)       AS podiums,
        COUNT(*) FILTER (WHERE r.grid = 1)            AS poles,
        COUNT(*) FILTER (WHERE r.fastestlap = 1)      AS fastest_laps,
        ROUND(SUM(r.points)::numeric, 2)              AS total_points
    FROM results r
    JOIN drivers d ON d.driverid = r.driverid
    GROUP BY d.driverid, d.forename, d.surname, d.nationality
)
SELECT
    driver,
    nationality,
    races,
    wins,
    podiums,
    poles,
    total_points,
    ROUND(100.0 * wins   / NULLIF(races,0), 2) AS win_pct,
    ROUND(100.0 * podiums/ NULLIF(races,0), 2) AS podium_pct
FROM driver_career
WHERE races >= 20
ORDER BY wins DESC, total_points DESC
LIMIT 25;


-- Q2. Driver rolling form - 5-race rolling average finishing position.
-- Good for spotting hot streaks and slumps.
SELECT
    d.forename || ' ' || d.surname AS driver,
    ra.year,
    ra.round,
    r.position,
    ROUND(AVG(r.position) OVER (
        PARTITION BY r.driverid
        ORDER BY ra.date
        ROWS BETWEEN 4 PRECEDING AND CURRENT ROW
    )::numeric, 2) AS rolling_avg_finish_5
FROM results r
JOIN drivers d ON d.driverid = r.driverid
JOIN races ra  ON ra.raceid   = r.raceid
WHERE r.position IS NOT NULL
ORDER BY driver, ra.date;


-- Q3. Teammate qualifying head-to-head - who out-qualified whom.
-- Joins the qualifying table on itself for same race + same constructor.
SELECT
    c.name                          AS constructor,
    ra.year,
    d1.surname                      AS driver_a,
    d2.surname                      AS driver_b,
    COUNT(*) FILTER (WHERE q1.position < q2.position) AS a_ahead,
    COUNT(*) FILTER (WHERE q1.position > q2.position) AS b_ahead,
    COUNT(*)                                           AS rounds
FROM qualifying q1
JOIN qualifying q2
  ON q1.raceid        = q2.raceid
 AND q1.constructorid = q2.constructorid
 AND q1.driverid      < q2.driverid
JOIN races         ra ON ra.raceid        = q1.raceid
JOIN constructors  c  ON c.constructorid  = q1.constructorid
JOIN drivers       d1 ON d1.driverid      = q1.driverid
JOIN drivers       d2 ON d2.driverid      = q2.driverid
GROUP BY c.name, ra.year, d1.surname, d2.surname
HAVING COUNT(*) >= 10
ORDER BY ra.year DESC, constructor;


-- Q4. Overtaking ability - average grid-to-finish delta (positions gained).
-- Positive = driver regularly gains places from start to finish.
SELECT
    d.forename || ' ' || d.surname AS driver,
    COUNT(*) AS races,
    ROUND(AVG(r.grid     )::numeric, 2) AS avg_grid,
    ROUND(AVG(r.position )::numeric, 2) AS avg_finish,
    ROUND(AVG(r.grid - r.position)::numeric, 2) AS avg_places_gained
FROM results r
JOIN drivers d ON d.driverid = r.driverid
WHERE r.position IS NOT NULL
  AND r.grid > 0
GROUP BY d.driverid, d.forename, d.surname
HAVING COUNT(*) >= 30
ORDER BY avg_places_gained DESC
LIMIT 25;


-- Q5. Youngest / oldest race winners ever.
-- Uses AGE() to compute exact years at race date.
SELECT
    d.forename || ' ' || d.surname AS driver,
    ra.year,
    ra.date AS race_date,
    d.dob,
    EXTRACT(YEAR FROM AGE(ra.date, d.dob)) AS age_years
FROM results r
JOIN drivers d ON d.driverid = r.driverid
JOIN races   ra ON ra.raceid = r.raceid
WHERE r.position = 1
  AND d.dob IS NOT NULL
ORDER BY age_years ASC
LIMIT 10;


-- =====================================================================
-- SECTION 2 - CONSTRUCTOR ANALYTICS
-- =====================================================================

-- Q6. Constructor dominance era - share of season points by year.
-- Shows which team owned which era (Ferrari 2000s, Red Bull 2010s/2020s, Mercedes 2014–20).
WITH season_points AS (
    SELECT
        ra.year,
        cr.constructorid,
        SUM(cr.points) AS points
    FROM constructor_results cr
    JOIN races ra ON ra.raceid = cr.raceid
    GROUP BY ra.year, cr.constructorid
),
year_totals AS (
    SELECT year, SUM(points) AS total_points FROM season_points GROUP BY year
)
SELECT
    sp.year,
    c.name AS constructor,
    sp.points,
    ROUND(100.0 * sp.points / NULLIF(yt.total_points,0), 2) AS pct_of_season_points,
    RANK() OVER (PARTITION BY sp.year ORDER BY sp.points DESC) AS season_rank
FROM season_points sp
JOIN year_totals   yt ON yt.year = sp.year
JOIN constructors  c  ON c.constructorid = sp.constructorid
ORDER BY sp.year DESC, season_rank;


-- Q7. Constructor reliability - DNF rate per season.
-- A DNF = statusid <> 1 (anything other than "Finished").
SELECT
    ra.year,
    c.name AS constructor,
    COUNT(*)                                   AS entries,
    COUNT(*) FILTER (WHERE s.status <> 'Finished'
                       AND s.status NOT LIKE '+%')  AS dnfs,
    ROUND(100.0 * COUNT(*) FILTER (WHERE s.status <> 'Finished'
                                     AND s.status NOT LIKE '+%')
                / COUNT(*), 2) AS dnf_pct
FROM results r
JOIN races        ra ON ra.raceid = r.raceid
JOIN constructors c  ON c.constructorid = r.constructorid
JOIN status       s  ON s.statusid = r.statusid
GROUP BY ra.year, c.name
HAVING COUNT(*) >= 10
ORDER BY ra.year DESC, dnf_pct ASC;


-- Q8. Constructor pit stop efficiency - median pit stop duration per season.
-- Uses PERCENTILE_CONT for robust central tendency (avoids outliers).
SELECT
    ra.year,
    c.name AS constructor,
    COUNT(*) AS pit_stops,
    ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ps.milliseconds) / 1000.0)::numeric, 3)
        AS median_pit_seconds,
    ROUND((MIN(ps.milliseconds) / 1000.0)::numeric, 3) AS fastest_pit_seconds
FROM pit_stops ps
JOIN results r  ON r.raceid  = ps.raceid
                AND r.driverid = ps.driverid
JOIN races   ra ON ra.raceid = ps.raceid
JOIN constructors c ON c.constructorid = r.constructorid
WHERE ps.milliseconds BETWEEN 15000 AND 60000  -- filter out red-flag / broken stops
GROUP BY ra.year, c.name
HAVING COUNT(*) >= 20
ORDER BY ra.year DESC, median_pit_seconds ASC;


-- =====================================================================
-- SECTION 3 - CIRCUIT ANALYTICS
-- =====================================================================

-- Q9. Circuit difficulty - DNF rate per circuit across all history.
-- Monaco, Spa, Interlagos usually rank high; Monza stays low.
SELECT
    c.name AS circuit,
    c.country,
    COUNT(*) AS entries,
    COUNT(*) FILTER (WHERE s.status <> 'Finished' AND s.status NOT LIKE '+%') AS dnfs,
    ROUND(100.0 * COUNT(*) FILTER (WHERE s.status <> 'Finished'
                                     AND s.status NOT LIKE '+%')
                / COUNT(*), 2) AS dnf_pct
FROM results r
JOIN races   ra ON ra.raceid    = r.raceid
JOIN circuits c ON c.circuitid  = ra.circuitid
JOIN status  s  ON s.statusid   = r.statusid
GROUP BY c.circuitid, c.name, c.country
HAVING COUNT(*) >= 200
ORDER BY dnf_pct DESC
LIMIT 25;


-- Q10. Pole-to-win conversion per circuit.
-- Shows where qualifying matters (narrow street circuits)
-- vs where the race is wide-open (long straights with DRS).
WITH race_poles AS (
    SELECT r.raceid, r.driverid AS pole_driver
    FROM results r
    WHERE r.grid = 1
),
race_winners AS (
    SELECT r.raceid, r.driverid AS winner
    FROM results r
    WHERE r.position = 1
)
SELECT
    c.name AS circuit,
    COUNT(*) AS races,
    COUNT(*) FILTER (WHERE rp.pole_driver = rw.winner) AS pole_wins,
    ROUND(100.0 * COUNT(*) FILTER (WHERE rp.pole_driver = rw.winner)
                / COUNT(*), 2) AS pole_to_win_pct
FROM races ra
JOIN circuits     c  ON c.circuitid = ra.circuitid
JOIN race_poles   rp ON rp.raceid   = ra.raceid
JOIN race_winners rw ON rw.raceid   = ra.raceid
GROUP BY c.name
HAVING COUNT(*) >= 5
ORDER BY pole_to_win_pct DESC;


-- Q11. Circuit pit-stop profile - avg stops per driver per race.
-- Tire-wear circuits (Silverstone, Suzuka) have more stops; smooth tracks fewer.
SELECT
    c.name AS circuit,
    COUNT(DISTINCT ps.raceid)                       AS races,
    ROUND(COUNT(*)::numeric
          / NULLIF(COUNT(DISTINCT (ps.raceid, ps.driverid)),0), 2) AS avg_stops_per_car
FROM pit_stops ps
JOIN races    ra ON ra.raceid = ps.raceid
JOIN circuits c  ON c.circuitid = ra.circuitid
GROUP BY c.name
ORDER BY avg_stops_per_car DESC;


-- =====================================================================
-- SECTION 4 - SEASON / CHAMPIONSHIP ANALYTICS
-- =====================================================================

-- Q12. Championship progression - running driver standings through the season.
-- Power BI can animate this as a line chart with a year slicer.
SELECT
    ra.year,
    ra.round,
    d.forename || ' ' || d.surname AS driver,
    SUM(r.points) OVER (
        PARTITION BY ra.year, r.driverid
        ORDER BY ra.round
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_points
FROM results r
JOIN races   ra ON ra.raceid = r.raceid
JOIN drivers d  ON d.driverid = r.driverid
ORDER BY ra.year, ra.round, running_points DESC;


-- Q13. Closest championship battles - final-round gap between P1 and P2.
SELECT year, winner, runner_up, points_gap
FROM (
    SELECT
        ra.year,
        d.forename || ' ' || d.surname AS driver,
        ds.points,
        ds.position,
        LEAD(ds.points) OVER (PARTITION BY ra.year ORDER BY ds.position) AS next_points,
        LEAD(d.forename || ' ' || d.surname)
            OVER (PARTITION BY ra.year ORDER BY ds.position)            AS next_driver
    FROM driver_standings ds
    JOIN races   ra ON ra.raceid = ds.raceid
    JOIN drivers d  ON d.driverid = ds.driverid
    WHERE (ra.year, ra.round) IN (
        SELECT year, MAX(round) FROM races GROUP BY year
    )
) final_standings
CROSS JOIN LATERAL (SELECT driver AS winner, next_driver AS runner_up,
                           ROUND((points - next_points)::numeric, 1) AS points_gap) l
WHERE position = 1
ORDER BY points_gap ASC
LIMIT 15;


-- Q14. Rookie-season leaderboard - best points total in a driver's first F1 season.
WITH driver_debut AS (
    SELECT r.driverid, MIN(ra.year) AS first_year
    FROM results r JOIN races ra ON ra.raceid = r.raceid
    GROUP BY r.driverid
)
SELECT
    d.forename || ' ' || d.surname AS driver,
    dd.first_year AS rookie_season,
    ROUND(SUM(r.points)::numeric, 1) AS rookie_points,
    COUNT(*) FILTER (WHERE r.position = 1) AS rookie_wins,
    COUNT(*) FILTER (WHERE r.position <= 3) AS rookie_podiums
FROM results r
JOIN races        ra ON ra.raceid = r.raceid
JOIN drivers      d  ON d.driverid = r.driverid
JOIN driver_debut dd ON dd.driverid = r.driverid AND ra.year = dd.first_year
GROUP BY d.driverid, d.forename, d.surname, dd.first_year
ORDER BY rookie_points DESC
LIMIT 20;


-- =====================================================================
-- SECTION 5 - RACE-LEVEL ANALYTICS
-- =====================================================================

-- Q15. Biggest comebacks - largest positive grid-to-finish delta in a single race.
SELECT
    ra.year, ra.round,
    c.name AS circuit,
    d.forename || ' ' || d.surname AS driver,
    r.grid,
    r.position AS finish,
    (r.grid - r.position) AS places_gained
FROM results r
JOIN races    ra ON ra.raceid = r.raceid
JOIN circuits c  ON c.circuitid = ra.circuitid
JOIN drivers  d  ON d.driverid = r.driverid
WHERE r.position IS NOT NULL AND r.grid > 0
ORDER BY places_gained DESC
LIMIT 20;


-- Q16. Lap-time consistency - within-race lap time standard deviation per driver.
-- Lower = more metronomic; high = battling traffic or variable pace.
SELECT
    ra.year, ra.round,
    d.forename || ' ' || d.surname AS driver,
    COUNT(*)                                                     AS laps,
    ROUND(AVG(lt.milliseconds)::numeric / 1000.0, 3)             AS avg_lap_s,
    ROUND(STDDEV(lt.milliseconds)::numeric / 1000.0, 3)          AS stddev_lap_s
FROM lap_times lt
JOIN races   ra ON ra.raceid = lt.raceid
JOIN drivers d  ON d.driverid = lt.driverid
GROUP BY ra.year, ra.round, d.driverid, d.forename, d.surname
HAVING COUNT(*) >= 30
ORDER BY stddev_lap_s ASC
LIMIT 25;


-- Q17. Lead changes per race - how many times the race leader swapped.
-- Uses LAG on position=1 per lap.
WITH leaders AS (
    SELECT
        lt.raceid,
        lt.lap,
        lt.driverid,
        LAG(lt.driverid) OVER (PARTITION BY lt.raceid ORDER BY lt.lap) AS prev_leader
    FROM lap_times lt
    WHERE lt.position = 1
)
SELECT
    ra.year, ra.round,
    c.name AS circuit,
    COUNT(*) FILTER (WHERE driverid <> prev_leader) AS lead_changes
FROM leaders l
JOIN races    ra ON ra.raceid = l.raceid
JOIN circuits c  ON c.circuitid = ra.circuitid
GROUP BY ra.year, ra.round, c.name
ORDER BY lead_changes DESC
LIMIT 20;


-- =====================================================================
-- SECTION 6 - PIT STOP STRATEGY
-- =====================================================================

-- Q18. Stop-count strategy distribution per season - are 1-stoppers dead?
WITH stops_per_car AS (
    SELECT raceid, driverid, MAX(stop) AS total_stops
    FROM pit_stops
    GROUP BY raceid, driverid
)
SELECT
    ra.year,
    total_stops,
    COUNT(*) AS drivers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY ra.year), 2) AS pct_of_season
FROM stops_per_car sc
JOIN races ra ON ra.raceid = sc.raceid
GROUP BY ra.year, total_stops
ORDER BY ra.year DESC, total_stops;


-- Q19. Best pit stops of all time - sub-2-second pit stops.
SELECT
    ra.year, ra.round,
    c.name AS constructor,
    d.surname AS driver,
    ps.lap,
    ROUND(ps.milliseconds / 1000.0, 3) AS duration_s
FROM pit_stops ps
JOIN races        ra ON ra.raceid = ps.raceid
JOIN results      r  ON r.raceid = ps.raceid AND r.driverid = ps.driverid
JOIN constructors c  ON c.constructorid = r.constructorid
JOIN drivers      d  ON d.driverid = ps.driverid
WHERE ps.milliseconds < 2000
  AND ps.milliseconds > 1500     -- drop clearly-broken sub-1.5s rows
ORDER BY ps.milliseconds ASC
LIMIT 25;


-- =====================================================================
-- SECTION 7 - ADVANCED / CROSS-CUTTING
-- =====================================================================

-- Q20. Driver nationality medal table - total wins per nation.
SELECT
    d.nationality,
    COUNT(DISTINCT d.driverid) AS drivers,
    COUNT(*)                    AS wins
FROM results r
JOIN drivers d ON d.driverid = r.driverid
WHERE r.position = 1
GROUP BY d.nationality
ORDER BY wins DESC;


-- Q21. Teammate effect - difference between a driver's avg finish with their
-- best vs worst teammate pairing. Big number = driver highly dependent on car.
WITH pairings AS (
    SELECT
        r1.driverid,
        r2.driverid AS teammate,
        AVG(r1.position) AS avg_finish
    FROM results r1
    JOIN results r2
      ON r1.raceid        = r2.raceid
     AND r1.constructorid = r2.constructorid
     AND r1.driverid     <> r2.driverid
    WHERE r1.position IS NOT NULL
    GROUP BY r1.driverid, r2.driverid
)
SELECT
    d.forename || ' ' || d.surname AS driver,
    COUNT(*) AS teammates,
    ROUND(MIN(avg_finish)::numeric, 2) AS best_pairing_avg,
    ROUND(MAX(avg_finish)::numeric, 2) AS worst_pairing_avg,
    ROUND((MAX(avg_finish) - MIN(avg_finish))::numeric, 2) AS spread
FROM pairings p
JOIN drivers d ON d.driverid = p.driverid
GROUP BY d.driverid, d.forename, d.surname
HAVING COUNT(*) >= 3
ORDER BY spread DESC
LIMIT 20;


-- Q22. Podium streaks - longest consecutive-podium runs by a driver.
-- Classic "islands" problem solved with row_number difference.
WITH flagged AS (
    SELECT
        r.driverid, ra.date,
        CASE WHEN r.position <= 3 THEN 1 ELSE 0 END AS podium
    FROM results r JOIN races ra ON ra.raceid = r.raceid
),
grp AS (
    SELECT
        driverid, date, podium,
        ROW_NUMBER() OVER (PARTITION BY driverid ORDER BY date)
            - ROW_NUMBER() OVER (PARTITION BY driverid, podium ORDER BY date) AS island
    FROM flagged
)
SELECT
    d.forename || ' ' || d.surname AS driver,
    COUNT(*) AS streak_length,
    MIN(date) AS streak_start,
    MAX(date) AS streak_end
FROM grp g
JOIN drivers d ON d.driverid = g.driverid
WHERE podium = 1
GROUP BY d.driverid, d.forename, d.surname, island
ORDER BY streak_length DESC
LIMIT 15;


-- Q23. Era comparison - avg points per race per decade for top 10 drivers by era.
-- Normalises across rule changes (smaller grids, different scoring systems).
WITH per_driver_decade AS (
    SELECT
        CAST(ra.year / 10 AS INTEGER) * 10 AS decade,
        d.driverid,
        d.forename || ' ' || d.surname AS driver,
        COUNT(*) AS races,
        SUM(r.points) AS points
    FROM results r
    JOIN races   ra ON ra.raceid = r.raceid
    JOIN drivers d  ON d.driverid = r.driverid
    GROUP BY decade, d.driverid, d.forename, d.surname
    HAVING COUNT(*) >= 15
),
ranked AS (
    SELECT
        decade, driver, races, points,
        ROUND((points/races)::numeric, 2) AS points_per_race,
        RANK() OVER (PARTITION BY decade ORDER BY points/races DESC) AS rnk
    FROM per_driver_decade
)
SELECT decade, driver, races, points, points_per_race
FROM ranked
WHERE rnk <= 10
ORDER BY decade DESC, rnk;


-- Q24. Home-race advantage - do drivers perform better in their home country?
-- Matches driver.nationality to circuit.country via a small normalisation.
WITH nat_to_country AS (
    SELECT * FROM (VALUES
        ('British','UK'),('German','Germany'),('Italian','Italy'),
        ('French','France'),('Spanish','Spain'),('Brazilian','Brazil'),
        ('American','USA'),('Japanese','Japan'),('Finnish','Finland'),
        ('Dutch','Netherlands'),('Australian','Australia'),('Mexican','Mexico'),
        ('Canadian','Canada'),('Belgian','Belgium'),('Austrian','Austria'),
        ('Swiss','Switzerland'),('Monegasque','Monaco'),('Polish','Poland'),
        ('Russian','Russia'),('Thai','Thailand')
    ) AS t(nationality, country)
),
labelled AS (
    SELECT
        d.driverid,
        d.forename || ' ' || d.surname AS driver,
        CASE WHEN n.country = c.country THEN 'home' ELSE 'away' END AS race_type,
        r.position
    FROM results r
    JOIN drivers d ON d.driverid = r.driverid
    JOIN races   ra ON ra.raceid = r.raceid
    JOIN circuits c ON c.circuitid = ra.circuitid
    LEFT JOIN nat_to_country n ON n.nationality = d.nationality
    WHERE r.position IS NOT NULL
)
SELECT
    driver,
    COUNT(*) FILTER (WHERE race_type = 'home')               AS home_races,
    ROUND(AVG(position) FILTER (WHERE race_type = 'home')::numeric, 2) AS home_avg_finish,
    ROUND(AVG(position) FILTER (WHERE race_type = 'away')::numeric, 2) AS away_avg_finish,
    ROUND((AVG(position) FILTER (WHERE race_type = 'away')
         - AVG(position) FILTER (WHERE race_type = 'home'))::numeric, 2) AS home_boost
FROM labelled
GROUP BY driver
HAVING COUNT(*) FILTER (WHERE race_type = 'home') >= 5
ORDER BY home_boost DESC
LIMIT 20;


-- Q25. Most improved driver year-over-year (biggest points jump).
WITH season_points AS (
    SELECT
        r.driverid,
        ra.year,
        SUM(r.points) AS points
    FROM results r JOIN races ra ON ra.raceid = r.raceid
    GROUP BY r.driverid, ra.year
)
SELECT
    d.forename || ' ' || d.surname AS driver,
    sp.year,
    sp.points AS points_this_year,
    LAG(sp.points) OVER (PARTITION BY sp.driverid ORDER BY sp.year) AS points_last_year,
    ROUND((sp.points - LAG(sp.points) OVER (PARTITION BY sp.driverid ORDER BY sp.year))::numeric, 1) AS yoy_delta
FROM season_points sp
JOIN drivers d ON d.driverid = sp.driverid
ORDER BY yoy_delta DESC NULLS LAST
LIMIT 20;
