-- =====================================================================
-- EXPORT - write every dim/fact/summary to Parquet for Power BI.
-- =====================================================================
-- Power BI's native Parquet connector is fast, typed, and requires no ODBC.
-- After running this, import each file via Get data → Parquet.
-- =====================================================================

-- Make the output folder (DuckDB creates it automatically on write).

COPY dim_driver                   TO 'parquet_exports/dim_driver.parquet'                   (FORMAT PARQUET);
COPY dim_constructor              TO 'parquet_exports/dim_constructor.parquet'              (FORMAT PARQUET);
COPY dim_circuit                  TO 'parquet_exports/dim_circuit.parquet'                  (FORMAT PARQUET);
COPY dim_race                     TO 'parquet_exports/dim_race.parquet'                     (FORMAT PARQUET);
COPY dim_status                   TO 'parquet_exports/dim_status.parquet'                   (FORMAT PARQUET);
COPY dim_date                     TO 'parquet_exports/dim_date.parquet'                     (FORMAT PARQUET);

COPY fact_results                 TO 'parquet_exports/fact_results.parquet'                 (FORMAT PARQUET);
COPY fact_qualifying              TO 'parquet_exports/fact_qualifying.parquet'              (FORMAT PARQUET);
COPY fact_pit_stops               TO 'parquet_exports/fact_pit_stops.parquet'               (FORMAT PARQUET);
COPY fact_lap_times               TO 'parquet_exports/fact_lap_times.parquet'               (FORMAT PARQUET);

COPY v_driver_career_summary      TO 'parquet_exports/v_driver_career_summary.parquet'      (FORMAT PARQUET);
COPY v_driver_season_summary      TO 'parquet_exports/v_driver_season_summary.parquet'      (FORMAT PARQUET);
COPY v_constructor_season_summary TO 'parquet_exports/v_constructor_season_summary.parquet' (FORMAT PARQUET);
COPY v_circuit_summary            TO 'parquet_exports/v_circuit_summary.parquet'            (FORMAT PARQUET);
