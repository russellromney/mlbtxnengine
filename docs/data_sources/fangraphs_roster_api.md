# FanGraphs RosterResource API

## Overview

The FanGraphs RosterResource API provides comprehensive depth chart and roster data for all 30 MLB teams, including:

- **Depth chart positions** (starter, backup, depth)
- **Roster mechanics** (40-man status, option years, service time)
- **Player projections** (Steamer 2025)
- **Actual performance** (2024 season)
- **Contact quality metrics** (exit velocity, barrel rate, hard-hit rate)
- **Injury tracking** (current injury status and notes)

## API Endpoint

```
https://www.fangraphs.com/api/depth-charts/roster
```

### Parameters

- `teamid`: FanGraphs team ID (1-30)
- `loaddate`: Unix timestamp (current time)

### Example Request

```bash
curl 'https://www.fangraphs.com/api/depth-charts/roster?teamid=1&loaddate=1763497381' \
  -H 'accept: application/json' \
  -H 'cookie: [your-cookies-here]'
```

## Authentication

The API requires authentication via cookies. To obtain cookies:

1. Log in to FanGraphs.com
2. Open browser Developer Tools (F12)
3. Go to Network tab
4. Visit the API endpoint
5. Copy the `cookie:` header value

Set the `FG_COOKIES` environment variable:

```bash
export FG_COOKIES='your-cookie-string-here'
```

## Team ID Mapping

| Team ID | Team Code | Team Name |
|---------|-----------|-----------|
| 1       | LAA       | Angels    |
| 2       | ARI       | Diamondbacks |
| 3       | ATL       | Braves    |
| ...     | ...       | ...       |
| 30      | WSH       | Nationals |

## Response Structure

The API returns a JSON array of player objects. Each player object contains:

### Identifiers

- `playerid`: FanGraphs player ID
- `mlbamid`: MLB Advanced Media ID (for cross-referencing)
- `player`: Player name
- `teamid`: FanGraphs team ID
- `dbTeam`: Team code (e.g., "LAA")

### Depth Chart Fields

- `role`: Depth chart position (1 = starter, 2 = backup, 3+ = depth)
- `position`: Primary position (SS, CF, 1B, etc.)
- `type`: Roster level ("mlb-sl" for MLB, "aaa-sl" for AAA)
- `platoon`: Platoon designation

### Roster Mechanics

- `roster40`: On 40-man roster ("Y"/"N")
- `options`: Option years remaining (0-3)
- `servicetime`: Years of MLB service time (e.g., "2.170")
- `acquired`: How player was acquired (e.g., "Drafted 1st Rd (13) '22")
- `acquiredcode`: Acquisition code

### Biographical

- `age`: Player age
- `jnum`: Jersey number
- `bats`: Batting handedness (L/R/S)
- `throws`: Throwing handedness (L/R)
- `draftyear`, `draftround`, `draftpick`: Draft information
- `school`: College/school
- `country`: Country of origin
- `originalteam`: Original team

### Injury Tracking

- `injurynotes`: Current injury description
- `injurydate`: Injury date

### 2025 Projections (Steamer)

- `proj_PT`: Projected playing time (PA or IP)
- `proj_WAR`: Projected WAR
- `proj_bat_K%`: Projected strikeout rate
- `proj_bat_BB%`: Projected walk rate
- `proj_bat_HR`: Projected home runs
- `proj_bat_SB`: Projected stolen bases
- `proj_bat_AVG`: Projected batting average
- `proj_bat_OBP`: Projected on-base percentage
- `proj_bat_SLG`: Projected slugging percentage
- `proj_bat_wRC+`: Projected weighted runs created plus

### 2024 Actual Performance

- `actual_WAR`: 2024 actual WAR
- `actual_bat_*`: 2024 actual stats (same categories as projections)
- `actual_bat_PA`: 2024 plate appearances

### Contact Quality (2024 Statcast)

- `actual_bat_Events`: Batted ball events
- `actual_bat_EV`: Average exit velocity (mph)
- `actual_bat_Barrel%`: Barrel rate
- `actual_bat_HardHit%`: Hard-hit rate

## Data Quality Notes

1. **Completeness**: Not all players have complete data
   - Projections missing for some prospects
   - Contact quality metrics only for players with MLB PA
   - Service time may be blank for rookies

2. **Accuracy**: Depth charts reflect FanGraphs' assessment
   - Updated regularly during season
   - May not match team's official depth chart
   - Subject to change with transactions/injuries

3. **Timeliness**: Data reflects the `loaddate` timestamp
   - Depth charts updated with transactions
   - Projections are static (Steamer pre-season)
   - Actual stats updated periodically

## Data Pipeline

### 1. Fetch (scripts/fetch/fetch_fg_depth_charts.py)

Fetches roster data for all 30 teams from the API and saves as JSON files:

```bash
python scripts/fetch/fetch_fg_depth_charts.py --cookies $FG_COOKIES
```

Output: `data/raw/fg_rosters/team_XX_roster.json`

### 2. Load (baseball_dbt/scripts/load_fg_rosters.py)

Loads JSON files into `raw_fg_rosters` SQLite table:

```bash
uv run python baseball_dbt/scripts/load_fg_rosters.py
```

### 3. Transform (dbt models)

- **stg_fg_rosters**: Clean and standardize raw data
- **core_depth_charts**: Calculate depth scores and playing time multipliers
- **mart_***: Join with other data for analysis

## Use Cases

1. **Depth Chart Analysis**: Understand team needs and positional depth
2. **Roster Flexibility**: Identify players with option years remaining
3. **Service Time Projections**: Model arbitration and free agency timelines
4. **Development Tracking**: Compare projections to actuals (improving/declining)
5. **Contact Quality**: Identify players with strong underlying metrics
6. **Injury Monitoring**: Track current injuries and IL status

## Limitations

- Requires authentication (cookies expire periodically)
- Rate limiting should be respected (2-second delay between requests)
- Data is FanGraphs' interpretation (not official MLB data)
- Minor league depth charts less reliable than MLB
- Projections are static (pre-season Steamer)

## References

- FanGraphs RosterResource: https://www.fangraphs.com/roster-resource
- Steamer Projections: https://www.fangraphs.com/projections
- Service Time Explainer: https://www.mlb.com/glossary/transactions/service-time
