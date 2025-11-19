# Current Project Status

**Last Updated**: November 18, 2025

## ✅ Infrastructure Complete

### Project Structure
```
baseball/
├── data/
│   ├── raw/              # CSV seed files go here
│   ├── processed/        # Output from dbt
│   └── reference/        # Lookup tables
├── baseball_dbt/         # dbt project
│   ├── models/          # SQL transformations
│   ├── seeds/           # Static CSV data
│   └── dbt_project.yml
├── scripts/
│   ├── fetch/           # Data collection scripts
│   ├── process/         # Data loading/cleaning
│   └── utils/           # Shared utilities
└── baseball.db          # SQLite database (will be created)
```

### Technology Stack
- **Python 3.13** with uv package manager
- **SQLite** for data storage
- **dbt** for SQL transformations
- **pandas** for data manipulation
- **pybaseball** for MLB data access
- **requests + beautifulsoup4** for web scraping

### Documentation
- ✓ FRAMEWORK.md - System architecture
- ✓ DATA_ACQUISITION_PLAN.md - Data strategy
- ✓ DATABASE_SCHEMA.md - Complete database design
- ✓ MANUAL_DATA_COLLECTION.md - Instructions for manual data gathering

## 🚧 Current Challenge: Data Acquisition

### The Problem
Most MLB data sources don't have straightforward APIs or export options:

1. **FanGraphs**:
   - Has best projections and salary data
   - No public API
   - Requires manual CSV export or complex web scraping
   - Dynamic JavaScript content makes scraping difficult

2. **MLB Stats API**:
   - Good for current rosters and stats
   - Network timeout issues (may be regional/firewall)
   - Doesn't have projections or salary data

3. **pybaseball**:
   - Great library but API has changed
   - May not have 2026 projections yet
   - Best for historical data

### Current Options

**Option A: Manual Bootstrap** (RECOMMENDED TO START)
1. You manually export key CSVs from FanGraphs
2. Save to `data/raw/`
3. I build the processing pipeline
4. We get the system working end-to-end
5. Then automate data updates incrementally

**Option B: Deep Scraping**
1. I build Selenium-based scrapers for FanGraphs
2. Takes more time upfront
3. May be fragile (breaks when FanGraphs updates UI)
4. But enables automated updates

**Option C: Hybrid**
1. Manual export for initial dataset
2. Build scrapers for specific high-value automated tasks
3. Best of both worlds

## 📊 Data We Need (Priority Order)

### CRITICAL (Can't build without these)

#### 1. Player Projections
**Source**: FanGraphs Steamer 2026
- Batting: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer
- Pitching: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer
- **Action**: Click "Export Data" at bottom of each page
- **Save as**: `data/raw/raw_batting_projections.csv` and `data/raw/raw_pitching_projections.csv`
- **Columns needed**: Name, Team, WAR (minimum); more is better

#### 2. Current Rosters
**Source**: FanGraphs Depth Charts or MLB.com
- Need all 30 teams
- **Columns needed**: player_name, team_code, position, age
- **Estimate**: 30 teams × 40 players = ~1200 rows

#### 3. Salary/Contract Data
**Source**: FanGraphs Roster Resource
- Visit: https://www.fangraphs.com/roster-resource/payroll/[team]
- **Columns needed**: player_name, team_code, 2026_salary, years_remaining, aav
- **Estimate**: ~1200 rows (same as rosters)

### HIGH PRIORITY (Needed for realistic trades)

#### 4. Prospect Rankings
**Sources**: FanGraphs The Board + MLB Pipeline
- Top 100 overall minimum
- Ideally top 30 per team
- **Columns needed**: player_name, team_code, position, fv (future value), eta, rank

#### 5. Free Agent Market
**Source**: MLB Trade Rumors
- URL: https://www.mlbtraderumors.com/2025/10/2025-26-mlb-free-agents.html
- **Columns needed**: player_name, position, age, projected_years, projected_aav

### NICE TO HAVE (Can add later)

- Team payroll summaries
- Historical transaction data
- Advanced metrics (Statcast, etc.)
- Minor league stats

## 🎯 Immediate Next Step

**I recommend**: Let's do a manual bootstrap with just the Mariners + a few key trade partners to validate the entire pipeline.

**Minimum Viable Dataset**:
1. **Projections**: Export FanGraphs batting + pitching (all teams, ~2000 players total)
2. **Mariners Roster**: Just SEA depth chart (40 players)
3. **Trade Partner Rosters**: 5-10 key teams (Yankees, Rays, etc.)
4. **Mariners Prospects**: Top 30
5. **Free Agents**: Top 50

This gets us:
- ✓ End-to-end pipeline working
- ✓ Can generate Mariners scenarios
- ✓ Validates the approach
- ✓ Much faster than scraping everything

Then expand to full league once proven.

**What do you think?** Should I:
1. Create a minimal data template you can fill in quickly?
2. Build the data loading + dbt pipeline assuming manual CSVs?
3. Focus on getting one complete dataset (projections) working first?

## 📝 What's Been Built

### Scripts
- `scripts/utils/scraper.py` - Web scraping utilities
- `scripts/fetch/fetch_projections.py` - FanGraphs projection fetcher (needs manual export)
- `scripts/fetch/fetch_rosters.py` - MLB Stats API fetcher (network issues)
- `scripts/fetch/fetch_all_data.py` - Orchestrator script

### Database Design
- Complete 4-layer schema (raw → staging → core → marts)
- dbt project configured for SQLite
- Ready for data once we have CSVs

### Still Need to Build
- Data loading script (CSV → SQLite)
- dbt models (SQL transformations)
- Transaction validation logic
- Scenario generation code

## 🤔 Decision Point

**You need to choose how to proceed:**

**Path 1: Quick MVP** (my recommendation)
- Manual export of minimal data
- I build complete pipeline for that data
- Validate approach with Mariners scenarios
- Expand from there

**Path 2: Complete Automation**
- I spend time building comprehensive scrapers
- Slower start but more sustainable
- Risk of scraping being fragile

**Path 3: Wait for Better Data Source**
- Research if there are MLB data APIs I don't know about
- Check if anyone has already solved this
- Consider paid data sources

Let me know which path and I'll execute!
