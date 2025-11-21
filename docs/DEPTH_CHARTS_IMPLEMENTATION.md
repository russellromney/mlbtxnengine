# Depth Charts Implementation - Track A Complete

## What We Built

We've implemented a complete **depth chart analysis system** that integrates FanGraphs RosterResource data into your baseball valuation framework. This enables **team-context valuations** where the same player can have different values to different teams based on their depth charts and needs.

## Components Created

### 1. Data Fetcher (`scripts/fetch/fetch_fg_depth_charts.py`)

An automated script that fetches roster and depth chart data for all 30 MLB teams from the FanGraphs API.

**Features**:
- Fetches all 30 team rosters in a single run
- Handles authentication via cookies (environment variable or CLI argument)
- Rate limiting (2-second delay between requests)
- Saves individual team JSON files + combined file
- Progress tracking and error handling

**Usage**:
```bash
# Set your FanGraphs cookies
export FG_COOKIES='your-cookie-string-from-browser'

# Run the fetcher
python scripts/fetch/fetch_fg_depth_charts.py

# Or pass cookies directly
python scripts/fetch/fetch_fg_depth_charts.py --cookies 'your-cookie-string'
```

**Output**: `data/raw/fg_rosters/team_XX_roster.json` (30 files + combined)

### 2. Data Loader (`baseball_dbt/scripts/load_fg_rosters.py`)

Loads the JSON roster data into a SQLite `raw_fg_rosters` table.

**Features**:
- Creates comprehensive table schema with 40+ fields
- Handles missing/null values gracefully
- Deduplicates based on primary key (playerid, teamid, season)
- Progress tracking

**Usage**:
```bash
uv run python baseball_dbt/scripts/load_fg_rosters.py
```

**Output**: `raw_fg_rosters` table with ~900 MLB players

### 3. Staging Model (`stg_fg_rosters.sql`)

A dbt view that cleans and standardizes the raw roster data.

**Key Transformations**:
- Standardizes column names (depth_chart_role, option_years_remaining, etc.)
- Converts flags to binary (is_on_40man, is_injured)
- Calculates derived metrics (war_projection_delta, wrc_plus_projection_delta)
- Filters to MLB-level players only (excludes minors)

**Usage**: Automatically built with `dbt run`

### 4. Core Model (`core_depth_charts.sql`)

A dbt table that calculates depth chart positions, organizational depth scores, and displacement scenarios.

**Key Calculations**:
- **Playing time multipliers** (starter = 1.0×, backup = 0.6×, depth = 0.3×)
- **Adjusted WAR** (projected WAR × playing time multiplier)
- **Depth quality scores** (weighted sum of player quality at each position)
- **Position weakness flags** (starter WAR < 2.0)
- **Strong depth flags** (3+ players, competent backup)
- **Displacement analysis** (who loses playing time if you add a player)

**Usage**: Automatically built with `dbt run`

### 5. Documentation

Created comprehensive documentation:

- **fangraphs_roster_api.md**: API structure, authentication, field definitions
- **03_depth_charts.md**: Depth chart methodology, calculations, use cases

## Data Available

The system provides access to:

### Depth Chart Data
- Depth chart role (1 = starter, 2 = backup, 3+ = depth)
- Position designation
- Playing time expectations
- Organizational depth scores by position/team

### Roster Mechanics
- **40-man roster status** (critical for roster planning)
- **Option years remaining** (0-3, affects roster flexibility)
- **Service time** (years toward free agency/arbitration)
- **Acquisition method** (draft, trade, FA)

### Performance Data
- **2025 Projections** (Steamer WAR, wRC+, etc.)
- **2024 Actuals** (full season stats)
- **Contact Quality** (exit velocity, barrel rate, hard-hit rate)
- **Development trajectory** (proj vs actual comparison)

### Injury Tracking
- Current injury status (binary flag)
- Injury notes (description)
- Injury date

## How to Use This System

### Step 1: Fetch the Data

Get your FanGraphs cookies:
1. Log in to FanGraphs.com
2. Open Developer Tools (F12) → Network tab
3. Visit: https://www.fangraphs.com/api/depth-charts/roster?teamid=1
4. Copy the `cookie:` header value

Run the fetcher:
```bash
export FG_COOKIES='your-cookies-here'
python scripts/fetch/fetch_fg_depth_charts.py
```

### Step 2: Load into Database

```bash
uv run python baseball_dbt/scripts/load_fg_rosters.py
```

### Step 3: Build dbt Models

```bash
cd baseball_dbt
uv run dbt run -m stg_fg_rosters core_depth_charts
```

### Step 4: Query the Data

```sql
-- Find teams with weaknesses at premium positions
SELECT
  team_code,
  depth_chart_position,
  starter_war,
  depth_quality_score,
  is_position_weakness
FROM core_depth_charts
WHERE is_position_weakness = 1
  AND depth_chart_position IN ('C', 'SS', 'CF')
  AND is_starter = 1
ORDER BY starter_war ASC;

-- Identify players who would be displaced by adding a new SS to Mariners
SELECT
  player_name,
  depth_chart_role,
  proj_war,
  would_displace_player,
  would_displace_war
FROM core_depth_charts
WHERE team_code = 'SEA'
  AND depth_chart_position = 'SS'
ORDER BY depth_chart_role;
```

## Integration with Existing Framework

### Current Valuation (Already Built)

```
Adjusted Surplus Value =
  Base Surplus (WAR × $8M - Salary)
  + Position Flexibility Bonus
  + Prospect Upside Bonus
```

### Next Step: Team-Context Valuation (To Be Built)

```
Team-Specific Value = Adjusted Surplus Value × Context Multipliers

WHERE Context Multipliers =
  Depth Multiplier × Window Multiplier × Need Multiplier
```

**Depth Multiplier** (now available!):
- 1.3× if player addresses a **position weakness** (starter WAR < 2.0)
- 0.7× if team has **strong depth** at the position (redundant)
- 1.0× neutral

**Window Multiplier** (to be built):
- Based on team's competitive window (win-now, competing, rebuilding)
- Different weights for immediate production vs. long-term value

**Need Multiplier** (to be built):
- Based on overall team needs and strategy
- Considers roster composition, payroll, etc.

## Example: Real-World Application

Let's say you're evaluating **Willy Adames (SS, 4 WAR, $20M salary)**:

### Universal Trade Value (Current Framework)

```
Base Surplus = (4 WAR × $8M) - $20M = $12M
Position Flex Bonus = $0 (pure SS)
Prospect Upside = $0 (veteran)
Total = $12M
```

### Team-Specific Value (New Framework)

**For Mariners** (weak at SS, 1.5 WAR starter):
```
Depth Multiplier = 1.3× (addresses weakness)
Team-Specific Value = $12M × 1.3 = $15.6M
Net Impact = 4.0 WAR - 1.5 WAR = +2.5 WAR
```

**For Dodgers** (strong at SS, 5.0 WAR starter):
```
Depth Multiplier = 0.7× (redundant depth)
Team-Specific Value = $12M × 0.7 = $8.4M
Net Impact = Blocks better player (negative value)
```

**Same player, nearly 2× difference in value** based on team context.

## What's Next (Phase 1b)

Now that we have depth charts, the next high-priority items are:

### 1. Competitive Window Classification
Create `mart_team_competitive_windows` to classify teams:
- Win-now (0-2 years): Premium on immediate production
- Competing (2-4 years): Balanced approach
- Opening window (3-5 years): Premium on prospects/young players
- Rebuilding: Maximize future value only

### 2. Team-Context Valuation Model
Create `mart_trade_values_team_context` that joins:
- Existing `mart_trade_values_enhanced_v2` (universal values)
- `core_depth_charts` (depth multipliers)
- `mart_team_competitive_windows` (window multipliers)

To produce: **team-specific player valuations**

### 3. Needs Matching Engine
Create `mart_team_needs` that summarizes:
- Positional weaknesses by team
- Depth surplus areas (tradeable assets)
- Priority rankings

### 4. Option Years Value Model
Use `option_years_remaining` data to calculate:
- Roster flexibility premium (more options = more valuable)
- DFA risk (0 options = harder to move up/down)

## Files Created

```
baseball/
├── scripts/
│   └── fetch/
│       └── fetch_fg_depth_charts.py          # API fetcher
├── baseball_dbt/
│   ├── scripts/
│   │   └── load_fg_rosters.py                # Data loader
│   └── models/
│       ├── staging/
│       │   └── stg_fg_rosters.sql            # Staging model
│       └── core/
│           └── core_depth_charts.sql         # Core model
└── docs/
    ├── data_sources/
    │   └── fangraphs_roster_api.md           # API documentation
    └── methodology/
        └── 03_depth_charts.md                # Methodology docs
```

## Summary

✅ **Track A (Depth Charts) - COMPLETE**

We've successfully built:
1. ✅ Automated data fetcher for FanGraphs depth charts
2. ✅ Data loader into SQLite
3. ✅ Staging model for clean data
4. ✅ Core depth chart model with advanced calculations
5. ✅ Comprehensive documentation

**This unlocks team-context valuations** - the same player now has different values to different teams based on their depth charts and needs.

**Next**: Build competitive window classification and team-context valuation models (Phase 1b) to complete the contextualized valuation framework.
