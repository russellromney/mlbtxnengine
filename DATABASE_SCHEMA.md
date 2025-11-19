# Database Schema Design

## Overview

Using SQLite with dbt for transformation pipeline:
- **Raw layer**: Exactly as scraped/downloaded (seeds or loaded via Python)
- **Staging layer**: Cleaned, standardized (dbt models as views)
- **Core layer**: Merged, enriched (dbt models as tables)
- **Marts layer**: Business logic, analytics-ready (dbt models as tables)

## Schema Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                         RAW LAYER (seeds)                        │
├─────────────────────────────────────────────────────────────────┤
│ raw_batting_projections                                         │
│ raw_pitching_projections                                        │
│ raw_rosters                                                     │
│ raw_salaries                                                    │
│ raw_prospects                                                   │
│ raw_free_agents                                                 │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                      STAGING LAYER (views)                       │
├─────────────────────────────────────────────────────────────────┤
│ stg_projections           (standardized names, positions)       │
│ stg_rosters               (clean team codes, positions)         │
│ stg_salaries              (parse contract details)              │
│ stg_prospects             (consistent rankings)                 │
│ stg_free_agents           (normalized                          │ contracts)
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                       CORE LAYER (tables)                        │
├─────────────────────────────────────────────────────────────────┤
│ players                   (unified player records)              │
│ contracts                 (financial details)                   │
│ prospects                 (farm system players)                 │
│ teams                     (team metadata)                       │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                       MARTS LAYER (tables)                       │
├─────────────────────────────────────────────────────────────────┤
│ mart_team_rosters         (full rosters with projections)      │
│ mart_trade_values         (surplus value calculations)         │
│ mart_free_agent_market    (available FAs with fit scores)      │
│ mart_team_needs           (analytical team needs)              │
└─────────────────────────────────────────────────────────────────┘
```

## Raw Layer Tables (CSV Seeds)

### raw_batting_projections
Manual export from FanGraphs
```sql
CREATE TABLE raw_batting_projections (
    player_name TEXT,
    team TEXT,
    g INT,
    pa INT,
    ab INT,
    h INT,
    hr INT,
    r INT,
    rbi INT,
    sb INT,
    bb_pct REAL,
    k_pct REAL,
    avg REAL,
    obp REAL,
    slg REAL,
    woba REAL,
    wrc_plus INT,
    bsr REAL,
    off REAL,
    def REAL,
    war REAL
);
```

### raw_pitching_projections
```sql
CREATE TABLE raw_pitching_projections (
    player_name TEXT,
    team TEXT,
    w INT,
    l INT,
    sv INT,
    g INT,
    gs INT,
    ip REAL,
    k_9 REAL,
    bb_9 REAL,
    hr_9 REAL,
    babip REAL,
    lob_pct REAL,
    gb_pct REAL,
    hr_fb REAL,
    era REAL,
    fip REAL,
    xfip REAL,
    war REAL
);
```

### raw_rosters
From MLB Stats API or scraped
```sql
CREATE TABLE raw_rosters (
    player_name TEXT,
    team_code TEXT,
    mlb_id INT,
    position TEXT,
    age INT,
    bats TEXT,
    throws TEXT,
    service_time TEXT
);
```

### raw_salaries
From FanGraphs Roster Resource
```sql
CREATE TABLE raw_salaries (
    player_name TEXT,
    team_code TEXT,
    salary_2026 INT,
    years_remaining INT,
    total_value INT,
    aav INT,
    club_options TEXT,  -- JSON array
    player_options TEXT,  -- JSON array
    no_trade_clause BOOLEAN
);
```

### raw_prospects
From FanGraphs The Board + MLB Pipeline
```sql
CREATE TABLE raw_prospects (
    player_name TEXT,
    team_code TEXT,
    position TEXT,
    age INT,
    fv INT,  -- Future Value (20-80 scale)
    eta INT,  -- Year
    rank_overall INT,
    rank_org INT,
    source TEXT  -- 'fangraphs' or 'mlb_pipeline'
);
```

### raw_free_agents
From MLB Trade Rumors
```sql
CREATE TABLE raw_free_agents (
    player_name TEXT,
    age INT,
    position TEXT,
    projected_years INT,
    projected_aav INT,
    qualifying_offer BOOLEAN,
    draft_pick_compensation TEXT
);
```

## Staging Layer (dbt Models)

### stg_projections
Combines batting + pitching, standardizes names
```sql
-- models/staging/stg_projections.sql
WITH batting AS (
    SELECT
        TRIM(player_name) AS player_name,
        UPPER(COALESCE(team, 'FA')) AS team_code,
        war,
        'BAT' AS player_type,
        g, pa, ab, h, hr, r, rbi, sb,
        bb_pct, k_pct, avg, obp, slg, woba, wrc_plus,
        bsr, off, def
    FROM {{ ref('raw_batting_projections') }}
),
pitching AS (
    SELECT
        TRIM(player_name) AS player_name,
        UPPER(COALESCE(team, 'FA')) AS team_code,
        war,
        'PIT' AS player_type,
        w, l, sv, g, gs, ip, k_9, bb_9, hr_9,
        babip, lob_pct, gb_pct, hr_fb, era, fip, xfip
    FROM {{ ref('raw_pitching_projections') }}
)
SELECT * FROM batting
UNION ALL
SELECT * FROM pitching
```

### stg_rosters
Clean team codes, standardize positions
```sql
-- models/staging/stg_rosters.sql
SELECT
    TRIM(player_name) AS player_name,
    UPPER(team_code) AS team_code,
    mlb_id,
    UPPER(position) AS position,
    age,
    UPPER(bats) AS bats,
    UPPER(throws) AS throws,
    service_time
FROM {{ ref('raw_rosters') }}
WHERE team_code IS NOT NULL
```

### stg_salaries
Parse contract structure
```sql
-- models/staging/stg_salaries.sql
SELECT
    TRIM(player_name) AS player_name,
    UPPER(team_code) AS team_code,
    salary_2026,
    years_remaining,
    total_value,
    aav,
    club_options,
    player_options,
    no_trade_clause
FROM {{ ref('raw_salaries') }}
```

## Core Layer (dbt Models)

### players
Unified player records with projections
```sql
-- models/core/players.sql
WITH roster_base AS (
    SELECT DISTINCT
        player_name,
        team_code,
        mlb_id,
        position,
        age,
        bats,
        throws
    FROM {{ ref('stg_rosters') }}
),
projection_data AS (
    SELECT
        player_name,
        team_code,
        war,
        player_type
    FROM {{ ref('stg_projections') }}
)
SELECT
    {{ dbt_utils.generate_surrogate_key(['r.player_name', 'r.team_code']) }} AS player_id,
    r.player_name,
    r.team_code,
    r.mlb_id,
    r.position,
    r.age,
    r.bats,
    r.throws,
    p.war AS projected_war_2026,
    p.player_type,
    CURRENT_TIMESTAMP AS updated_at
FROM roster_base r
LEFT JOIN projection_data p
    ON r.player_name = p.player_name
    AND r.team_code = p.team_code
```

### contracts
Financial details
```sql
-- models/core/contracts.sql
SELECT
    {{ dbt_utils.generate_surrogate_key(['player_name', 'team_code']) }} AS player_id,
    player_name,
    team_code,
    salary_2026,
    years_remaining,
    total_value,
    aav,
    club_options,
    player_options,
    no_trade_clause,
    CURRENT_TIMESTAMP AS updated_at
FROM {{ ref('stg_salaries') }}
```

### prospects
Farm system players
```sql
-- models/core/prospects.sql
WITH ranked_prospects AS (
    SELECT
        player_name,
        team_code,
        position,
        age,
        fv,
        eta,
        rank_overall,
        rank_org,
        source,
        ROW_NUMBER() OVER (
            PARTITION BY player_name, team_code
            ORDER BY rank_overall NULLS LAST
        ) AS rn
    FROM {{ ref('raw_prospects') }}
)
SELECT
    {{ dbt_utils.generate_surrogate_key(['player_name', 'team_code']) }} AS prospect_id,
    player_name,
    team_code,
    position,
    age,
    fv,
    eta,
    rank_overall,
    rank_org,
    source,
    CURRENT_TIMESTAMP AS updated_at
FROM ranked_prospects
WHERE rn = 1  -- Deduplicate
```

### teams
Team metadata and aggregates
```sql
-- models/core/teams.sql
WITH team_war AS (
    SELECT
        team_code,
        SUM(projected_war_2026) AS total_projected_war
    FROM {{ ref('players') }}
    GROUP BY team_code
),
team_payroll AS (
    SELECT
        team_code,
        SUM(salary_2026) AS total_payroll_2026,
        SUM(aav) AS luxury_tax_payroll
    FROM {{ ref('contracts') }}
    GROUP BY team_code
)
SELECT
    t.team_code,
    t.team_name,
    w.total_projected_war,
    p.total_payroll_2026,
    p.luxury_tax_payroll,
    CURRENT_TIMESTAMP AS updated_at
FROM {{ ref('team_reference') }} t
LEFT JOIN team_war w ON t.team_code = w.team_code
LEFT JOIN team_payroll p ON t.team_code = p.team_code
```

## Marts Layer (Analytics)

### mart_team_rosters
Full rosters with all details
```sql
-- models/marts/mart_team_rosters.sql
SELECT
    p.team_code,
    p.player_name,
    p.position,
    p.age,
    p.projected_war_2026,
    c.salary_2026,
    c.aav,
    c.years_remaining,
    c.no_trade_clause,
    CASE
        WHEN p.projected_war_2026 > 5 THEN 'Star'
        WHEN p.projected_war_2026 > 3 THEN 'Above Average'
        WHEN p.projected_war_2026 > 1 THEN 'Average'
        ELSE 'Below Average'
    END AS player_tier
FROM {{ ref('players') }} p
LEFT JOIN {{ ref('contracts') }} c
    ON p.player_id = c.player_id
ORDER BY p.team_code, p.projected_war_2026 DESC
```

### mart_trade_values
Surplus value calculations (WAR above replacement cost)
```sql
-- models/marts/mart_trade_values.sql
WITH player_value AS (
    SELECT
        p.player_id,
        p.player_name,
        p.team_code,
        p.projected_war_2026,
        c.aav,
        c.years_remaining,
        -- Simplified surplus value: (WAR * $8M) - salary
        (p.projected_war_2026 * 8000000) - COALESCE(c.salary_2026, 0) AS surplus_value_2026
    FROM {{ ref('players') }} p
    LEFT JOIN {{ ref('contracts') }} c ON p.player_id = c.player_id
)
SELECT
    *,
    CASE
        WHEN surplus_value_2026 > 30000000 THEN 'Elite Asset'
        WHEN surplus_value_2026 > 15000000 THEN 'High Value'
        WHEN surplus_value_2026 > 5000000 THEN 'Positive Value'
        WHEN surplus_value_2026 > 0 THEN 'Slight Positive'
        ELSE 'Negative Value'
    END AS trade_value_tier
FROM player_value
ORDER BY surplus_value_2026 DESC
```

### mart_team_needs
Analytical assessment of team needs
```sql
-- models/marts/mart_team_needs.sql
WITH position_war AS (
    SELECT
        team_code,
        CASE
            WHEN position IN ('C') THEN 'C'
            WHEN position IN ('1B') THEN '1B'
            WHEN position IN ('2B') THEN '2B'
            WHEN position IN ('3B') THEN '3B'
            WHEN position IN ('SS') THEN 'SS'
            WHEN position IN ('LF', 'CF', 'RF', 'OF') THEN 'OF'
            WHEN position IN ('SP') THEN 'SP'
            WHEN position IN ('RP', 'CL') THEN 'RP'
            ELSE 'UTIL'
        END AS position_group,
        SUM(projected_war_2026) AS position_war
    FROM {{ ref('players') }}
    GROUP BY team_code, position_group
)
SELECT
    team_code,
    position_group,
    position_war,
    CASE
        WHEN position_war < 1 THEN 'Critical Need'
        WHEN position_war < 2 THEN 'Significant Need'
        WHEN position_war < 3 THEN 'Moderate Need'
        ELSE 'Adequate'
    END AS need_level
FROM position_war
ORDER BY team_code, position_war ASC
```

## Reference Tables

### team_reference
Static team data (seed)
```sql
-- seeds/team_reference.csv
team_code,team_name,division,league
ARI,Diamondbacks,NL West,NL
ATL,Braves,NL East,NL
...
```

## dbt Execution Flow

1. **Load raw data**: CSV seeds or Python scripts → raw tables
2. **Run dbt models**: `uv run dbt run`
   - Staging models (views) clean and standardize
   - Core models (tables) merge and enrich
   - Marts models (tables) create analytics layer
3. **Test data quality**: `uv run dbt test`
4. **Generate docs**: `uv run dbt docs generate && dbt docs serve`

## Benefits of This Approach

1. **Version Control**: All transformations in SQL, tracked in git
2. **Documentation**: dbt auto-generates lineage and docs
3. **Testing**: Built-in data quality tests
4. **Incremental**: Easy to add new data sources
5. **Reproducible**: Anyone can rebuild the database
6. **Portable**: SQLite = single file, easy to share
