# F1 Analytics Dashboard (1950-2024)

An end-to-end analytics project on 75 years of Formula 1 data. Raw Kaggle CSVs are cleaned with Python, loaded into a DuckDB analytical database, modelled as a star schema, exported to Parquet, and visualised in a four-page interactive Power BI dashboard.

The project started as a PostgreSQL coursework submission (DMQL) and was ported to a modern analytics stack for performance and portability.

**[Open the live dashboard](https://app.powerbi.com/view?r=eyJrIjoiNjJlNDQ2MzgtMzFkYy00MmFkLTg3NDYtOWFjMGM1Y2EyMDk0IiwidCI6Ijk2NDY0YThhLWY4ZWQtNDBiMS05OWUyLTVmNmI1MGEyMDI1MCIsImMiOjN9&embedImagePlaceholder=true&pageName=2c3f041043a6942a04a0)** (Power BI public embed, no login required)

## Stack

DuckDB, Python, Parquet, Power BI, DAX.

## Dashboard

### Overview

All-time totals, the season-by-season points race for the top ten drivers, wins by constructor, and share of wins by driver nationality.

![Overview page](screenshots/0.png)

### Drivers

Pick any of the 860+ drivers from the searchable slicer. The KPI row, career timeline (wins per season plus points trend), and top five favourite circuits all refresh live. The leaderboard at the bottom stays unfiltered so the GOATs are always visible for context.

![Drivers page](screenshots/1.png)

### Constructors

Decade slicer plus a stacked-column view of points per season for the top five teams. The jump in the late 2000s is a real effect: F1 changed its points system in 2010. A full leaderboard sits underneath.

![Constructors page](screenshots/2.png)

### Race Deep-Dive

Cascading slicers let you pick any season, then any round in that season. The lap-by-lap position tracker plots all twenty drivers across every lap of the selected race, with P1 pinned at the top of the chart. Draws from 589,000+ lap-time rows.

![Race Deep-Dive page](screenshots/3.png)

## Why these design choices

**DuckDB instead of PostgreSQL.** DuckDB speaks Postgres-flavoured SQL so the analytical queries barely changed during the port. No server to run, no password to remember, and reading CSVs is a one-liner. It has become the default analytical engine for this kind of workload in 2024-25.

**Star schema on top of 3NF.** The raw database is a normalised 3NF schema (13 tables with foreign keys), which is right for data integrity but painful for dashboards because every filter triggers five or more joins. The analytical layer reshapes the raw tables into six dimensions, four fact tables, and four pre-aggregated summary tables. Power BI's columnar engine (VertiPaq) is designed for this shape.

**Parquet as the handoff.** Instead of connecting Power BI to DuckDB over ODBC, the pipeline exports each dim/fact/summary to a typed, compressed Parquet file. Power BI reads Parquet natively. Both tools stay decoupled.

**Searchable dropdown with 860+ drivers.** A plain list slicer is unusable at that scale. The dashboard uses dropdown-style slicers with search enabled so a viewer can type "Ham" and get Hamilton.

**Cascading slicers on the race page.** Pick a season, the round slicer only offers rounds that existed that season. That is not the default Power BI behaviour; it relies on the underlying `dim_race` dimension keeping the season/round pair.

## Pipeline

```text
cleaned_data/*.csv
        |
        v
  create_duckdb.sql     schema DDL
  load_duckdb.sql       CSV -> tables
  views_duckdb.sql      star schema + pre-aggregates
  export_parquet.sql    14 Parquet files for Power BI
        |
        v
  f1.duckdb                  analytical DB for ad-hoc SQL
  parquet_exports/*.parquet  -> imported into Power BI
```

One command runs the whole pipeline end-to-end:

```bash
python build_pipeline.py
```

Prints a sanity check on row counts per table at the end.

## Analytical SQL

`analysis.sql` contains 25 self-contained queries grouped by theme: driver careers, constructor dominance, circuit difficulty, championship battles, pit strategy, comebacks, home-race advantage. The queries use window functions, FILTER aggregates, CTEs, percentiles, and the islands-and-gaps pattern.

## DAX

`dax_measures.md` contains 30+ measures used by the dashboard: core counts, rate KPIs, position metrics, time intelligence (YoY, same-period-last-year), running totals, rankings, pit-stop and lap-time stats, and a few composite indices.

## Repository layout

```text
Final_Project_DMQL/
├── preprocessing.ipynb           Kaggle CSV cleanup
├── cleaned_data/                 loaded CSVs
│
├── create_duckdb.sql             DuckDB schema (13 tables)
├── load_duckdb.sql               CSV to table loads, FK-safe order
├── views_duckdb.sql              star schema views and pre-aggregates
├── export_parquet.sql            writes Parquet for Power BI
├── build_pipeline.py             one-command pipeline driver
│
├── analysis.sql                  25 analytical queries
├── dax_measures.md               DAX reference used in the dashboard
├── f1_theme.json                 Power BI theme
├── F1_Dashboard.pbix             the dashboard file
├── screenshots/                  dashboard screenshots
│
└── create.sql, load.sql          original PostgreSQL schema (academic)
```

## Build from scratch

```bash
pip install duckdb
python build_pipeline.py
```

Outputs `f1.duckdb` and `parquet_exports/*.parquet`. Open `F1_Dashboard.pbix` in Power BI Desktop, refresh, done.

## Data source

[Formula 1 World Championship (1950-2024)](https://www.kaggle.com/datasets/rohanrao/formula-1-world-championship-1950-2020) by Rohan Rao. Underlying data from the Ergast Developer API.

## Next steps

- Race-winner prediction model (gradient-boosted classifier on grid, qualifying delta, circuit history, constructor form).
- dbt-duckdb layer for model lineage, tests, and docs.
- Live refresh from the Ergast API after every race.
