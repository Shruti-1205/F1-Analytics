# DAX Measures - F1 Analytics Power BI Dashboard

Paste each block into Power BI as a **New Measure** under the `_Measures` table (create an empty table called `_Measures` first - see the Power BI guide). Every measure here references the star-schema views from [dashboard_views.sql](dashboard_views.sql).

Organised by page so you can add just what you need per page.

---

## 1. Core counts (used on every page)

```DAX
Total Races = COUNTROWS ( fact_results )
```

```DAX
Total Wins = SUM ( fact_results[is_win] )
```

```DAX
Total Podiums = SUM ( fact_results[is_podium] )
```

```DAX
Total Poles = SUM ( fact_results[is_pole] )
```

```DAX
Total Points = SUM ( fact_results[points] )
```

```DAX
Total DNFs = SUM ( fact_results[is_dnf] )
```

```DAX
Fastest Laps = SUM ( fact_results[is_fastest_lap] )
```

```DAX
Points Finishes = SUM ( fact_results[is_points_finish] )
```

---

## 2. Rate measures (KPI cards)

```DAX
Win Rate % =
DIVIDE ( [Total Wins], [Total Races], 0 ) * 100
```

```DAX
Podium Rate % =
DIVIDE ( [Total Podiums], [Total Races], 0 ) * 100
```

```DAX
Pole Rate % =
DIVIDE ( [Total Poles], [Total Races], 0 ) * 100
```

```DAX
DNF Rate % =
DIVIDE ( [Total DNFs], [Total Races], 0 ) * 100
```

```DAX
Points per Race =
DIVIDE ( [Total Points], [Total Races], 0 )
```

---

## 3. Position-based measures

```DAX
Avg Finish Position =
AVERAGE ( fact_results[finish_position] )
```

```DAX
Avg Grid Position =
AVERAGE ( fact_results[grid_position] )
```

```DAX
Avg Places Gained =
AVERAGE ( fact_results[places_gained] )
```

```DAX
Best Finish =
MIN ( fact_results[finish_position] )
```

---

## 4. Time intelligence (season trends)

Requires a relationship `dim_date[date_key] → fact_results[race_date]`.

```DAX
Points LY =
CALCULATE ( [Total Points], SAMEPERIODLASTYEAR ( dim_date[date_key] ) )
```

```DAX
Points YoY % =
VAR _curr = [Total Points]
VAR _prev = [Points LY]
RETURN
    DIVIDE ( _curr - _prev, _prev ) * 100
```

```DAX
Wins YoY Delta = [Total Wins] - CALCULATE ( [Total Wins], SAMEPERIODLASTYEAR ( dim_date[date_key] ) )
```

---

## 5. Running / cumulative measures

```DAX
Running Season Points =
VAR _season = SELECTEDVALUE ( dim_race[season] )
VAR _round  = MAX ( dim_race[round_number] )
RETURN
    CALCULATE (
        [Total Points],
        FILTER (
            ALL ( dim_race ),
            dim_race[season] = _season
         && dim_race[round_number] <= _round
        )
    )
```

```DAX
Career Cumulative Wins =
CALCULATE (
    [Total Wins],
    FILTER (
        ALL ( dim_race ),
        dim_race[race_date] <= MAX ( dim_race[race_date] )
    )
)
```

---

## 6. Ranking measures (for leaderboards)

```DAX
Driver Rank by Wins =
RANKX (
    ALL ( dim_driver[driver_name] ),
    [Total Wins],,
    DESC,
    DENSE
)
```

```DAX
Driver Rank by Points =
RANKX (
    ALL ( dim_driver[driver_name] ),
    [Total Points],,
    DESC,
    DENSE
)
```

```DAX
Constructor Season Rank =
RANKX (
    ALL ( dim_constructor[constructor_name] ),
    [Total Points],,
    DESC,
    DENSE
)
```

---

## 7. Pit stop measures (strategy page)

```DAX
Total Pit Stops = COUNTROWS ( fact_pit_stops )
```

```DAX
Median Pit Stop (s) =
MEDIAN ( fact_pit_stops[stop_seconds] )
```

```DAX
Fastest Pit Stop (s) =
CALCULATE (
    MIN ( fact_pit_stops[stop_seconds] ),
    fact_pit_stops[is_clean_stop] = 1
)
```

```DAX
Avg Stops per Car =
DIVIDE (
    [Total Pit Stops],
    DISTINCTCOUNT ( fact_pit_stops[race_key] ) * DISTINCTCOUNT ( fact_pit_stops[driver_key] ),
    0
)
```

---

## 8. Lap time measures (race deep-dive page)

```DAX
Avg Lap (s) = AVERAGE ( fact_lap_times[lap_seconds] )
```

```DAX
Fastest Lap (s) = MIN ( fact_lap_times[lap_seconds] )
```

```DAX
Lap Consistency (s) = STDEV.P ( fact_lap_times[lap_seconds] )
```

---

## 9. Advanced / signature measures

These are the ones that will stand out to a recruiter - put at least one on the Overview page.

```DAX
Championship Gap (pts) =
VAR _season = SELECTEDVALUE ( dim_race[season] )
VAR _byDriver =
    ADDCOLUMNS (
        VALUES ( dim_driver[driver_name] ),
        "@pts",
        CALCULATE ( [Total Points], dim_race[season] = _season )
    )
VAR _top = MAXX ( _byDriver, [@pts] )
VAR _second =
    MAXX (
        FILTER ( _byDriver, [@pts] < _top ),
        [@pts]
    )
RETURN _top - _second
```

```DAX
Dominance Index =
-- Win rate weighted by field size - rewards winning in large grids.
VAR _wins  = [Total Wins]
VAR _races = [Total Races]
VAR _grid  = AVERAGE ( fact_results[grid_position] )
RETURN DIVIDE ( _wins * _grid, _races, 0 )
```

```DAX
Qualifying vs Race Delta =
AVERAGEX (
    FILTER ( fact_results, NOT ISBLANK ( fact_results[finish_position] ) ),
    fact_results[grid_position] - fact_results[finish_position]
)
```

```DAX
% of Season Wins =
DIVIDE (
    [Total Wins],
    CALCULATE (
        [Total Wins],
        ALLEXCEPT ( dim_race, dim_race[season] )
    ),
    0
) * 100
```

---

## 10. Conditional formatting helpers

Use these inside **Format → Conditional formatting → By field value** to colour cells.

```DAX
Win Rate Colour =
SWITCH (
    TRUE (),
    [Win Rate %] >= 20, "#0E7C3A",
    [Win Rate %] >= 10, "#F2B827",
    [Win Rate %] >   0, "#A7A7A7",
    "#4B4B4B"
)
```

```DAX
Form Arrow =
VAR _delta = [Wins YoY Delta]
RETURN
    SWITCH (
        TRUE (),
        _delta > 0, UNICHAR ( 9650 ),  -- ▲
        _delta < 0, UNICHAR ( 9660 ),  -- ▼
        UNICHAR ( 9644 )               -- ▬
    )
```

---

## Formatting cheat-sheet

After creating each measure, set its format in the **Measure tools** ribbon:

| Measure type       | Format         | Decimal places |
| ------------------ | -------------- | -------------- |
| Counts (Wins etc.) | Whole number   | 0              |
| Points             | Decimal number | 0 or 1         |
| Rate %             | Percentage     | 1              |
| Positions          | Decimal number | 1              |
| Pit / lap seconds  | Decimal number | 3              |

Group all measures into folders (right-click → Display folder) to keep the model clean: **KPIs**, **Rates**, **Positions**, **Time Intelligence**, **Rankings**, **Pit Stops**, **Lap Times**, **Advanced**.
