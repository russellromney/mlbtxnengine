# Manual Data Collection Instructions

## Required Files

All files should be saved to `data/raw/` directory.

## 1. Player Projections (CRITICAL)

### Batting Projections
1. Visit: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer
2. At bottom of page, click "Export Data"
3. Save as: `data/raw/raw_batting_projections.csv`

### Pitching Projections
1. Visit: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer
2. At bottom of page, click "Export Data"
3. Save as: `data/raw/raw_pitching_projections.csv`

## 2. Team Rosters (HIGH PRIORITY)

For each team, visit FanGraphs depth chart and note 40-man roster.

**Shortcut**: Use MLB.com rosters
1. Visit: https://www.mlb.com/team/roster/40-man
2. Manually compile into CSV with columns:
   - player_name, team_code, position, age, bats, throws

Or use a roster export tool if available.

## 3. Salary/Contract Data (HIGH PRIORITY)

### Option A: FanGraphs (per team)
1. Visit: https://www.fangraphs.com/roster-resource/payroll/[team]
2. Copy table data for each team
3. Compile into CSV

### Option B: Spotrac
1. Visit: https://www.spotrac.com/mlb/payroll/
2. Export data if available

Required columns:
- player_name, team_code, salary_2026, years_remaining, aav

## 4. Prospect Rankings (MEDIUM PRIORITY)

### FanGraphs The Board
1. Visit: https://www.fangraphs.com/prospects/the-board
2. Export top prospects (filter by team if needed)
3. Save as: `data/raw/raw_prospects_fangraphs.csv`

### MLB Pipeline
1. Visit each team page: https://www.mlb.com/prospects/[team]
2. Compile top 30 per team
3. Save as: `data/raw/raw_prospects_pipeline.csv`

## 5. Free Agent Market (MEDIUM PRIORITY)

1. Visit: https://www.mlbtraderumors.com/2025/10/2025-26-mlb-free-agents.html
2. Copy free agent list
3. Compile into CSV with columns:
   - player_name, position, age

## After Collection

Once you have the CSV files in `data/raw/`, run:

```bash
uv run python scripts/process/load_to_sqlite.py
uv run dbt run
```

This will load the data into SQLite and run all transformations.
