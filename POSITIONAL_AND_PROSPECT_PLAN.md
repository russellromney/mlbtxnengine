# Positional Flexibility & Prospect Upside Plan

## Overview
Enhance the trade value system to account for:
1. **Multi-position flexibility** - players who can play multiple positions have higher value
2. **Prospect upside** - historical prospect rankings indicate growth potential

## Data Sources

### 1. Positional Flexibility
**Source**: FanGraphs Fielding Data (already downloaded)
- File: `fg fielding 2025 min 20 innings.csv`
- Contains: Primary position (Pos), defensive metrics (DRS, UZR, OAA), innings played
- Strategy:
  - Load fielding data for multiple years (2020-2025)
  - A player who has 100+ innings at multiple positions = multi-positional
  - Track position quality via defensive metrics (positive UZR/DRS = good defender at that position)

**Additional Data Needed**:
- FanGraphs fielding data for 2020-2024 (to build historical positional profile)
- Filter: Min 100 innings per position to establish competency

### 2. Prospect Rankings
**Source**: MLB Stats API
- Endpoint: `https://statsapi.mlb.com/api/v1/draft/prospects/{year}`
- Available: 2015-2024 historical prospect rankings
- Contains: Prospect rank, scouting grades, position, team

**Backup Source**: FanGraphs prospect rankings
- Manual export from "The Board" if needed
- More detailed scouting reports

## Database Schema Extensions

### New Tables

#### `raw_fielding_stats`
```sql
CREATE TABLE raw_fielding_stats (
    player_id TEXT,
    mlbam_id INTEGER,
    player_name TEXT,
    team_code TEXT,
    season INTEGER,
    position TEXT,           -- Primary position
    innings REAL,            -- Innings at this position
    drs REAL,                -- Defensive Runs Saved
    uzr REAL,                -- Ultimate Zone Rating
    oaa INTEGER,             -- Outs Above Average
    frm REAL,                -- Framing (catchers)
    arm INTEGER,             -- Arm value
    range_r REAL,            -- Range runs
    error_r REAL,            -- Error runs
    created_at TEXT,
    PRIMARY KEY (player_id, season, position)
);
```

#### `raw_prospect_rankings`
```sql
CREATE TABLE raw_prospect_rankings (
    prospect_id INTEGER,
    mlbam_id INTEGER,
    player_name TEXT,
    rank INTEGER,            -- Overall prospect rank (1-100, etc.)
    team_code TEXT,
    position TEXT,
    year INTEGER,            -- Ranking year
    source TEXT,             -- 'mlb_pipeline', 'fangraphs', etc.
    hit_grade REAL,          -- Scouting grades (20-80 scale)
    power_grade REAL,
    run_grade REAL,
    field_grade REAL,
    arm_grade REAL,
    overall_grade REAL,
    eta TEXT,                -- Estimated time of arrival
    created_at TEXT,
    PRIMARY KEY (prospect_id, year, source)
);
```

#### `player_position_flexibility` (derived table)
```sql
CREATE TABLE player_position_flexibility (
    player_id TEXT,
    player_name TEXT,
    primary_position TEXT,   -- Most innings played
    secondary_positions TEXT, -- JSON array of positions with 100+ innings
    positions_played INTEGER, -- Count of positions
    flexibility_score REAL,   -- Weighted score based on innings and quality
    season INTEGER,
    PRIMARY KEY (player_id, season)
);
```

## dbt Models

### Staging Layer

**`stg_fielding.sql`**
- Standardize fielding data across seasons
- Calculate position-specific metrics
- Handle team changes mid-season

**`stg_prospects.sql`**
- Unify prospect rankings from multiple sources
- Normalize scouting grades
- Track prospect progression year-over-year

### Core Layer

**`core_player_positions.sql`**
```sql
WITH position_history AS (
    SELECT
        player_id,
        player_name,
        season,
        position,
        innings,
        drs,
        uzr,
        ROW_NUMBER() OVER (PARTITION BY player_id, season ORDER BY innings DESC) as pos_rank
    FROM {{ ref('stg_fielding') }}
    WHERE innings >= 100
)

SELECT
    player_id,
    player_name,
    season,
    MAX(CASE WHEN pos_rank = 1 THEN position END) as primary_position,
    ARRAY_AGG(CASE WHEN pos_rank > 1 THEN position END) as secondary_positions,
    COUNT(DISTINCT position) as positions_played,
    -- Flexibility score: more positions + quality defense = higher score
    SUM(
        CASE
            WHEN pos_rank = 1 THEN innings * 1.0  -- Primary position
            WHEN pos_rank = 2 THEN innings * 0.7  -- Secondary
            ELSE innings * 0.4                     -- Tertiary+
        END * (1 + COALESCE(uzr, 0) / 100)        -- Bonus for good defense
    ) / 1000 as flexibility_score
FROM position_history
GROUP BY player_id, player_name, season
```

**`core_prospect_history.sql`**
```sql
SELECT
    player_id,
    player_name,
    year as ranking_year,
    rank as prospect_rank,
    overall_grade,
    -- Years since ranked (for prospect upside calculation)
    {{ var("target_season", 2026) }} - year as years_since_ranked,
    -- Prospect upside: higher rank + more recent = more upside
    CASE
        WHEN rank <= 10 THEN 100  -- Elite prospect
        WHEN rank <= 25 THEN 75   -- High prospect
        WHEN rank <= 50 THEN 50   -- Solid prospect
        WHEN rank <= 100 THEN 25  -- Fringe prospect
        ELSE 10                    -- Deep prospect
    END * EXP(-0.3 * ({{ var("target_season", 2026) }} - year)) as prospect_upside_score
FROM {{ ref('stg_prospects') }}
WHERE year >= {{ var("target_season", 2026) }} - 5  -- Last 5 years only
```

### Marts Layer

**`mart_trade_values_enhanced.sql`**
- Extend existing `mart_trade_values.sql`
- Add position flexibility bonus
- Add prospect upside bonus
- Calculate adjusted trade value

```sql
WITH base_trade_value AS (
    SELECT * FROM {{ ref('mart_trade_values') }}
),

position_flex AS (
    SELECT
        player_id,
        primary_position,
        positions_played,
        flexibility_score
    FROM {{ ref('core_player_positions') }}
    WHERE season = {{ var("target_season", 2026) }} - 1  -- Use last season
),

prospect_upside AS (
    SELECT
        player_id,
        MAX(prospect_upside_score) as max_prospect_upside
    FROM {{ ref('core_prospect_history') }}
    GROUP BY player_id
)

SELECT
    tv.*,
    pf.primary_position,
    pf.positions_played,
    pf.flexibility_score,
    pu.max_prospect_upside,
    -- Position flexibility bonus (in dollars)
    -- Multi-position players worth $2-5M more
    CASE
        WHEN pf.positions_played >= 3 THEN 5000000
        WHEN pf.positions_played = 2 THEN 2000000
        ELSE 0
    END as position_flex_bonus,
    -- Prospect upside bonus (in dollars)
    -- Former top prospects may still have upside
    COALESCE(pu.max_prospect_upside, 0) * 100000 as prospect_upside_bonus,
    -- Adjusted surplus value
    tv.surplus_value
        + CASE WHEN pf.positions_played >= 3 THEN 5000000 WHEN pf.positions_played = 2 THEN 2000000 ELSE 0 END
        + COALESCE(pu.max_prospect_upside, 0) * 100000
    as adjusted_surplus_value,
    -- Updated trade value tier
    CASE
        WHEN adjusted_surplus_value > 35000000 THEN 'Elite Asset'
        WHEN adjusted_surplus_value > 20000000 THEN 'High Value'
        WHEN adjusted_surplus_value > 8000000 THEN 'Positive Value'
        WHEN adjusted_surplus_value > 0 THEN 'Slight Positive'
        WHEN adjusted_surplus_value > -10000000 THEN 'Slight Negative'
        ELSE 'Negative Asset'
    END as adjusted_trade_value_tier
FROM base_trade_value tv
LEFT JOIN position_flex pf ON tv.player_id = pf.player_id
LEFT JOIN prospect_upside pu ON tv.player_id = pu.player_id
ORDER BY adjusted_surplus_value DESC NULLS LAST
```

## Implementation Steps

### Phase 1: Fielding Data (Positional Flexibility)
1. Download FanGraphs fielding data 2020-2025 (min 100 innings per position)
2. Create `scripts/process/load_fielding.py`
3. Load into `raw_fielding_stats` table
4. Build `stg_fielding.sql` and `core_player_positions.sql`
5. Test: Find multi-position players (Bobby Witt Jr: SS/3B, Ceddanne Rafaela: CF/2B/SS)

### Phase 2: Prospect Data
1. Create `scripts/fetch/fetch_prospects.py` using MLB Stats API
2. Fetch historical rankings 2015-2024
3. Load into `raw_prospect_rankings` table
4. Build `stg_prospects.sql` and `core_prospect_history.sql`
5. Test: Find players with prospect pedigree (Julio Rodríguez: former #3 prospect)

### Phase 3: Enhanced Trade Values
1. Build `mart_trade_values_enhanced.sql`
2. Join with position and prospect data
3. Calculate adjusted trade values
4. Compare Mariners assets with and without adjustments

## Expected Impact

### Examples

**Bobby Witt Jr. (SS/3B versatility)**
- Base surplus value: ~$25M
- Position flex bonus: +$2M (plays 2 positions well)
- Prospect upside: +$5M (former top-5 prospect, still young)
- **Adjusted value: $32M** → Elite Asset

**Julio Rodríguez (former elite prospect)**
- Base surplus value: $24M
- Position flex bonus: $0 (CF only)
- Prospect upside: +$10M (former #3 prospect in baseball)
- **Adjusted value: $34M** → Elite Asset tier upgrade

**Cal Raleigh (single position, no prospect pedigree)**
- Base surplus value: $32M
- Position flex bonus: $0 (C only)
- Prospect upside: $0 (never a top-100 prospect)
- **Adjusted value: $32M** → Stays Elite Asset

## Questions to Address

1. **Position scarcity**: Should we add position scarcity multiplier? (C, SS, CF more valuable than 1B, DH)
2. **Defensive quality threshold**: Require positive UZR/DRS to count as "can play" a position?
3. **Prospect decay**: How quickly does prospect upside fade? (Currently using exponential decay)
4. **Integration with WAR**: Should positional value already be captured in WAR projections?

## Files to Create

- `scripts/process/load_fielding.py`
- `scripts/fetch/fetch_prospects.py`
- `baseball_dbt/models/staging/stg_fielding.sql`
- `baseball_dbt/models/staging/stg_prospects.sql`
- `baseball_dbt/models/core/core_player_positions.sql`
- `baseball_dbt/models/core/core_prospect_history.sql`
- `baseball_dbt/models/marts/mart_trade_values_enhanced.sql`
