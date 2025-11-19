# Projection System Architecture

## Concept: Projection System Abstraction

Instead of hardcoding one projection system, we create a flexible framework that:
1. Supports multiple projection systems (Steamer, ZiPS, PECOTA, etc.)
2. Handles multi-year projections (1-year, 3-year, 5-year)
3. Tracks projection versions/vintages (when was projection made)
4. Enables comparison and accuracy analysis
5. Allows "swapping" projection systems for scenarios

## Database Schema

### Projection Systems as First-Class Entity

```sql
-- New table: projection_systems
CREATE TABLE projection_systems (
    system_id TEXT PRIMARY KEY,  -- 'steamer_2024', 'zips_2025_3yr'
    system_name TEXT,             -- 'Steamer', 'ZiPS'
    projection_year INT,          -- Year projections were made
    projection_horizon INT,       -- 1, 3, or 5 years
    vintage_date DATE,            -- When projection was published
    source TEXT,                  -- 'fangraphs', 'baseball_prospectus'
    notes TEXT
);

-- Updated: raw projections with system tracking
CREATE TABLE raw_batting_projections (
    system_id TEXT,               -- FK to projection_systems
    player_name TEXT,
    team TEXT,
    projection_season INT,        -- Which year this projection is FOR
    -- Standard stats
    g INT, pa INT, ab INT, h INT, hr INT, r INT, rbi INT, sb INT,
    bb_pct REAL, k_pct REAL, avg REAL, obp REAL, slg REAL,
    woba REAL, wrc_plus INT, bsr REAL, off REAL, def REAL, war REAL,
    -- Metadata
    created_at TIMESTAMP,
    PRIMARY KEY (system_id, player_name, team, projection_season)
);

CREATE TABLE raw_pitching_projections (
    system_id TEXT,
    player_name TEXT,
    team TEXT,
    projection_season INT,
    -- Standard stats
    w INT, l INT, sv INT, g INT, gs INT, ip REAL,
    k_9 REAL, bb_9 REAL, hr_9 REAL, babip REAL, lob_pct REAL,
    gb_pct REAL, hr_fb REAL, era REAL, fip REAL, xfip REAL, war REAL,
    -- Metadata
    created_at TIMESTAMP,
    PRIMARY KEY (system_id, player_name, team, projection_season)
);
```

## File Naming Convention

```
data/raw/projections/
├── steamer_2022_bat.csv          # Steamer preseason 2022, batting
├── steamer_2022_pit.csv          # Steamer preseason 2022, pitching
├── steamer_2023_bat.csv
├── steamer_2023_pit.csv
├── steamer_2024_bat.csv
├── steamer_2024_pit.csv
├── steamer_2025_bat.csv
├── steamer_2025_pit.csv
├── zips_2024_bat.csv             # ZiPS preseason 2024, batting (1yr)
├── zips_2024_pit.csv
├── zips_2025_3yr_bat.csv         # ZiPS 2025 3-year, batting
├── zips_2025_3yr_bat_2026.csv    # Year 2 of 3-year projection
├── zips_2025_3yr_bat_2027.csv    # Year 3 of 3-year projection
├── zips_2025_3yr_pit.csv
├── zips_2025_3yr_pit_2026.csv
├── zips_2025_3yr_pit_2027.csv
└── metadata.json                 # System metadata
```

### Metadata File Structure

```json
{
  "projection_systems": [
    {
      "system_id": "steamer_2024",
      "system_name": "Steamer",
      "projection_year": 2024,
      "projection_horizon": 1,
      "vintage_date": "2024-03-01",
      "source": "fangraphs",
      "files": {
        "batting": "steamer_2024_bat.csv",
        "pitching": "steamer_2024_pit.csv"
      }
    },
    {
      "system_id": "zips_2025_3yr",
      "system_name": "ZiPS",
      "projection_year": 2025,
      "projection_horizon": 3,
      "vintage_date": "2025-02-15",
      "source": "fangraphs",
      "files": {
        "batting_2025": "zips_2025_3yr_bat.csv",
        "batting_2026": "zips_2025_3yr_bat_2026.csv",
        "batting_2027": "zips_2025_3yr_bat_2027.csv",
        "pitching_2025": "zips_2025_3yr_pit.csv",
        "pitching_2026": "zips_2025_3yr_pit_2026.csv",
        "pitching_2027": "zips_2025_3yr_pit_2027.csv"
      }
    }
  ]
}
```

## dbt Models with Projection Flexibility

### Staging Layer

```sql
-- models/staging/stg_projections.sql
-- Unified projection view across all systems

{{ config(materialized='view') }}

WITH all_batting AS (
    SELECT
        system_id,
        TRIM(player_name) AS player_name,
        UPPER(COALESCE(team, 'FA')) AS team_code,
        projection_season,
        war,
        'BAT' AS player_type,
        g, pa, hr, wrc_plus, off, def
    FROM {{ ref('raw_batting_projections') }}
),

all_pitching AS (
    SELECT
        system_id,
        TRIM(player_name) AS player_name,
        UPPER(COALESCE(team, 'FA')) AS team_code,
        projection_season,
        war,
        'PIT' AS player_type,
        g, gs, ip, era, fip, xfip
    FROM {{ ref('raw_pitching_projections') }}
)

SELECT * FROM all_batting
UNION ALL
SELECT * FROM all_pitching
```

### Core Layer with System Selection

```sql
-- models/core/players_with_projections.sql
-- Join rosters with SELECTED projection system

{{ config(materialized='table') }}

WITH selected_system AS (
    -- This could be parameterized via dbt var
    SELECT '{{ var("projection_system", "steamer_2025") }}' AS system_id
),

selected_projections AS (
    SELECT
        p.*
    FROM {{ ref('stg_projections') }} p
    CROSS JOIN selected_system s
    WHERE p.system_id = s.system_id
)

SELECT
    r.player_name,
    r.team_code,
    r.position,
    r.age,
    p.projection_season,
    p.war AS projected_war,
    p.player_type,
    p.system_id
FROM {{ ref('stg_rosters') }} r
LEFT JOIN selected_projections p
    ON r.player_name = p.player_name
    AND r.team_code = p.team_code
    AND p.projection_season = {{ var("target_season", 2026) }}
```

### Mart: Multi-Year Projections

```sql
-- models/marts/mart_player_projections_multi_year.sql
-- Show all available projections for each player

{{ config(materialized='table') }}

SELECT
    player_name,
    team_code,
    system_id,
    projection_season,
    war,
    player_type,
    -- Aggregate stats by projection year
    RANK() OVER (
        PARTITION BY player_name, team_code, system_id
        ORDER BY projection_season
    ) AS projection_year_rank
FROM {{ ref('stg_projections') }}
ORDER BY player_name, system_id, projection_season
```

### Mart: Projection Comparison

```sql
-- models/marts/mart_projection_comparison.sql
-- Compare different systems for the same player/season

{{ config(materialized='table') }}

WITH steamer AS (
    SELECT
        player_name,
        team_code,
        projection_season,
        war AS steamer_war
    FROM {{ ref('stg_projections') }}
    WHERE system_id LIKE 'steamer_%'
        AND projection_season = {{ var("target_season", 2026) }}
),

zips AS (
    SELECT
        player_name,
        team_code,
        projection_season,
        war AS zips_war
    FROM {{ ref('stg_projections') }}
    WHERE system_id LIKE 'zips_%'
        AND projection_season = {{ var("target_season", 2026) }}
)

SELECT
    COALESCE(s.player_name, z.player_name) AS player_name,
    COALESCE(s.team_code, z.team_code) AS team_code,
    s.steamer_war,
    z.zips_war,
    (s.steamer_war + z.zips_war) / 2 AS consensus_war,
    ABS(s.steamer_war - z.zips_war) AS projection_spread
FROM steamer s
FULL OUTER JOIN zips z
    ON s.player_name = z.player_name
    AND s.team_code = z.team_code
ORDER BY consensus_war DESC
```

### Mart: Projection Accuracy Analysis

```sql
-- models/marts/mart_projection_accuracy.sql
-- Compare projections to actual results (requires actuals table)

{{ config(materialized='table') }}

WITH projections AS (
    SELECT
        player_name,
        team_code,
        system_id,
        projection_season,
        war AS projected_war
    FROM {{ ref('stg_projections') }}
),

actuals AS (
    SELECT
        player_name,
        team_code,
        season,
        war AS actual_war
    FROM {{ ref('actual_performance') }}  -- Would need to load this
)

SELECT
    p.system_id,
    p.projection_season,
    COUNT(*) AS num_players,
    AVG(a.actual_war - p.projected_war) AS avg_error,
    AVG(ABS(a.actual_war - p.projected_war)) AS avg_abs_error,
    STDDEV(a.actual_war - p.projected_war) AS error_stddev,
    -- By WAR tier
    AVG(CASE WHEN p.projected_war >= 5 THEN ABS(a.actual_war - p.projected_war) END) AS mae_stars,
    AVG(CASE WHEN p.projected_war BETWEEN 2 AND 5 THEN ABS(a.actual_war - p.projected_war) END) AS mae_regulars,
    AVG(CASE WHEN p.projected_war < 2 THEN ABS(a.actual_war - p.projected_war) END) AS mae_depth
FROM projections p
INNER JOIN actuals a
    ON p.player_name = a.player_name
    AND p.team_code = a.team_code
    AND p.projection_season = a.season
GROUP BY p.system_id, p.projection_season
ORDER BY p.projection_season DESC, avg_abs_error ASC
```

## Python Data Loading Script

```python
# scripts/process/load_projections.py

import sqlite3
import pandas as pd
import json
from pathlib import Path

class ProjectionLoader:
    """Load projection data with system tracking."""

    def __init__(self, db_path: str):
        self.db_path = db_path
        self.conn = sqlite3.connect(db_path)

    def load_metadata(self, metadata_path: Path):
        """Load projection system metadata."""
        with open(metadata_path) as f:
            metadata = json.load(f)

        systems_df = pd.DataFrame(metadata['projection_systems'])
        systems_df.to_sql('projection_systems', self.conn,
                         if_exists='replace', index=False)

        return metadata

    def load_projection_file(self, filepath: Path, system_id: str,
                            player_type: str, projection_season: int):
        """Load a single projection CSV."""

        df = pd.read_csv(filepath)

        # Add metadata columns
        df['system_id'] = system_id
        df['projection_season'] = projection_season
        df['created_at'] = pd.Timestamp.now()

        # Standardize column names (FanGraphs specific)
        column_map = {
            'Name': 'player_name',
            'Team': 'team',
            'G': 'g',
            'PA': 'pa',
            # ... map all columns
        }
        df = df.rename(columns=column_map)

        # Load to appropriate table
        table_name = f'raw_{player_type}_projections'
        df.to_sql(table_name, self.conn, if_exists='append', index=False)

        print(f"Loaded {len(df)} {player_type} projections for {system_id}/{projection_season}")

    def load_all_from_metadata(self, projections_dir: Path):
        """Load all projections defined in metadata.json."""

        metadata_path = projections_dir / 'metadata.json'
        metadata = self.load_metadata(metadata_path)

        for system in metadata['projection_systems']:
            system_id = system['system_id']
            files = system['files']

            # Handle both single-year and multi-year projections
            if 'batting' in files:
                # Single year
                season = system['projection_year']
                bat_file = projections_dir / files['batting']
                self.load_projection_file(bat_file, system_id, 'batting', season)

                pit_file = projections_dir / files['pitching']
                self.load_projection_file(pit_file, system_id, 'pitching', season)

            else:
                # Multi-year (ZiPS 3-year format)
                for key, filename in files.items():
                    player_type, year = key.rsplit('_', 1)
                    season = int(year)
                    filepath = projections_dir / filename
                    self.load_projection_file(filepath, system_id, player_type, season)
```

## Usage Pattern

### Setting Up Data

```bash
# User exports from FanGraphs and names files consistently:
data/raw/projections/
  steamer_2024_bat.csv
  steamer_2024_pit.csv
  steamer_2025_bat.csv
  steamer_2025_pit.csv
  zips_2025_3yr_bat.csv
  # ... etc

# Create metadata.json to describe the files

# Load into SQLite
uv run python scripts/process/load_projections.py
```

### Running dbt with Different Projections

```bash
# Use Steamer 2025 for 2026 season
uv run dbt run --vars '{"projection_system": "steamer_2025", "target_season": 2026}'

# Use ZiPS 3-year for 2027 season
uv run dbt run --vars '{"projection_system": "zips_2025_3yr", "target_season": 2027}'

# Compare systems
uv run dbt run --models mart_projection_comparison
```

## Benefits of This Approach

1. **Flexible**: Easy to add new projection systems
2. **Historical Analysis**: Can analyze projection accuracy over time
3. **Multi-year Planning**: ZiPS 3-year enables contract evaluation
4. **Consensus Projections**: Average Steamer + ZiPS for robustness
5. **Versioned**: Track when projections were made
6. **Reproducible**: Anyone can load their own projection preferences

## Data Collection Plan

### Phase 1: Historical Steamer (for validation)
Export from FanGraphs:
- 2024 preseason Steamer (batting + pitching)
- 2025 preseason Steamer (batting + pitching)

### Phase 2: Historical ZiPS
Export from FanGraphs:
- 2024 preseason ZiPS (if available)
- 2025 preseason ZiPS (if available)

### Phase 3: Future (when available)
- 2026 Steamer
- 2026-2028 ZiPS 3-year

### Phase 4: Actuals (for accuracy analysis)
- 2024 actual stats (from FanGraphs or Baseball Reference)
- Compare to 2024 preseason projections

## Next Steps

1. You export: Steamer 2024 + 2025 (batting + pitching) = 4 files
2. I build: Projection loading system + dbt models
3. We validate: Run analysis, check data quality
4. Add: ZiPS when available
5. Build: Projection accuracy analysis
6. Use: Best projections for Mariners scenarios
