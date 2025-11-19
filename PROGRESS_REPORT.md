# Progress Report: MLB Offseason Transaction Builder

## What Got Built (In the Last 30 Minutes!)

### ✅ Complete Data Pipeline

1. **Projection Data Loaded**
   - 10 CSV files (Steamer 2024-2026, ZiPS 2024-2025)
   - ~25,000 player projections across batting and pitching
   - Full system tracking (can switch between Steamer/ZiPS easily)

2. **SQLite Database Created** (`baseball.db`)
   - Raw tables: `raw_batting_projections`, `raw_pitching_projections`, `projection_systems`
   - 9.2 MB of projection data
   - Fully queryable

3. **dbt Transformation Pipeline**
   - **Staging**: `stg_projections` - unified view of all projections
   - **Core**: `players_current_projections` - parameterized by system/season
   - **Marts**: 3 analytics models
     - `mart_mariners_roster` - detailed Mariners analysis
     - `mart_team_projections` - all 30 teams ranked
     - `mart_projection_comparison` - Steamer vs ZiPS comparison

4. **Scripts Created**
   - `scripts/process/load_projections.py` - loads CSVs into SQLite with deduplication
   - Handles all projection systems automatically via metadata.json

## Key Insights from the Data

### 2026 Mariners Projections (Steamer)

**Top Batters**:
1. **Julio Rodríguez** - 5.6 WAR (30 HR, .274 AVG, 133 wRC+) ⭐
2. **Cal Raleigh** - 5.6 WAR (37 HR, .230 AVG, 129 wRC+) ⭐
3. Josh Naylor - 2.35 WAR (22 HR, .265 AVG)
4. J.P. Crawford - 2.07 WAR (10 HR, .241 AVG)
5. Randy Arozarena - 1.91 WAR (21 HR, .233 AVG)

**Top Pitchers**:
1. **Bryan Woo** - 3.3 WAR (195 IP, 3.59 ERA) 🔥
2. **Logan Gilbert** - 3.17 WAR (166 IP, 3.39 ERA)
3. **George Kirby** - 3.16 WAR (178 IP, 3.50 ERA)
4. Luis Castillo - 2.36 WAR (181 IP, 3.86 ERA)
5. Bryce Miller - 1.37 WAR (143 IP, 4.19 ERA)

**Team Totals**:
- **Batting WAR**: 24.04 (4th in MLB!)
- **Pitching WAR**: TBD
- 2 star batters (5+ WAR)
- 3 above-average starters (3+ WAR)

## What's Ready to Use

### Query Examples

```bash
# View Mariners roster
sqlite3 baseball.db "SELECT * FROM mart_mariners_roster ORDER BY war DESC LIMIT 20"

# Compare all teams
sqlite3 baseball.db "SELECT * FROM mart_team_projections WHERE player_type = 'BAT' ORDER BY total_war DESC"

# Individual player lookup
sqlite3 baseball.db "SELECT * FROM players_current_projections WHERE player_name LIKE 'Julio%'"

# Run dbt with different projections
uv run dbt run --project-dir ./baseball_dbt --profiles-dir . --vars '{"projection_system": "zips_2025", "target_season": 2025}'
```

## What Still Needs to Be Done

### Immediate (To Start Transaction Scenarios)

1. **Salary/Contract Data**
   - Export from FanGraphs Roster Resource for all teams
   - Add `raw_salaries` table
   - Join with projections to calculate trade value

2. **Prospect Rankings**
   - Export FanGraphs The Board (top 100)
   - Export MLB Pipeline top 30 per team
   - Add `raw_prospects` table
   - Needed for trade value calculations

3. **Free Agent Market**
   - Export from MLB Trade Rumors
   - Add `raw_free_agents` table
   - Track qualifying offers, draft pick compensation

4. **Current Rosters**
   - Get actual 40-man rosters
   - Could use MLB.com or FanGraphs depth charts
   - Match projections to actual roster spots

### Short-term (Transaction Logic)

5. **Trade Value Calculator**
   - Implement surplus value formula: (WAR × $8M) - salary
   - Prospect equivalency table
   - Positional adjustment factors

6. **Transaction Validation Engine**
   - Check 40-man roster limits
   - Verify salary cap/luxury tax
   - Match team needs (batting weak vs pitching weak)
   - No-trade clause checking

7. **Roster Construction Logic**
   - Position coverage requirements
   - Starter vs bench allocation
   - Rotation depth (need 5+ starters)
   - Bullpen composition (LHP/RHP balance)

### Medium-term (Scenario Generation)

8. **Mariners Needs Analysis**
   - Current roster gaps (need another bat? bullpen help?)
   - Budget constraints
   - Prospect capital available

9. **Trade Partner Identification**
   - Teams with surplus at Mariners' needs
   - Teams needing what Mariners have surplus
   - Match making algorithm

10. **Generate First Transaction Sets**
    - 10 different offseason scenarios
    - Each with 5-15 transactions
    - Varying philosophies (win-now, balanced, future-focused)

### Long-term (Web Tool)

11. **Web Interface**
    - Flask or FastAPI backend
    - React frontend
    - Interactive scenario builder
    - Real-time validation feedback

## Data Export Checklist for Next Session

When you're ready to continue, please export:

### Priority 1: Salaries (CRITICAL for trade value)
Visit each team on FanGraphs:
- Example: https://www.fangraphs.com/roster-resource/payroll/mariners
- Export to CSV or copy table data
- Need: player_name, team, 2026_salary, years_remaining, aav

### Priority 2: Prospects (HIGH for trades)
- FanGraphs The Board: https://www.fangraphs.com/prospects/the-board
- MLB Pipeline: https://www.mlb.com/prospects
- Export top 100 overall + top 30 per team

### Priority 3: Free Agents (HIGH for signings)
- MLB Trade Rumors: https://www.mlbtraderumors.com/2025/10/2025-26-mlb-free-agents.html
- Need: player_name, position, age, projected contract

### Priority 4: Rosters (MEDIUM for validation)
- 40-man rosters for all 30 teams
- Can use MLB.com or FanGraphs depth charts

## Architecture Highlights

### Why This Is Awesome

1. **Multi-System Projections**
   - Switch between Steamer/ZiPS with one parameter
   - Compare different projection systems
   - Add PECOTA or custom models easily

2. **Historical Tracking**
   - Have 2024, 2025, 2026 projections
   - Can analyze projection accuracy
   - See how players are trending year-over-year

3. **dbt Transformations**
   - SQL-based, version controlled
   - Easy to modify logic
   - Self-documenting with dbt docs
   - Testable with dbt test

4. **Scalable Architecture**
   - Raw → Staging → Core → Marts
   - Can add new data sources without breaking existing models
   - Parameterized for flexibility

5. **Ready for ML**
   - All data in structured DB
   - Easy to export for modeling
   - Could build projection models (as you mentioned!)

## Fun ML Idea You Mentioned

**"Make an ML model that copies ZiPS projections"**

This is actually brilliant for several reasons:
1. Could train on historical ZiPS projections vs actuals
2. Learn what factors ZiPS weights heavily
3. Create custom projections for players ZiPS doesn't cover
4. Interpolate between Steamer and ZiPS for consensus
5. Adjust for specific team contexts (ballpark, lineup protection)

With the data we now have (3 years of Steamer + ZiPS), this is totally doable!

## File Structure

```
baseball/
├── baseball.db                              # SQLite database (9.2 MB)
├── data/
│   └── raw/
│       └── projections/
│           ├── steamer_2024_bat.csv        ✓
│           ├── steamer_2024_pit.csv        ✓
│           ├── steamer_2025_bat.csv        ✓
│           ├── steamer_2025_pit.csv        ✓
│           ├── steamer_2026_bat.csv        ✓
│           ├── steamer_2026_pit.csv        ✓
│           ├── zips_2024_bat.csv           ✓
│           ├── zips_2024_pit.csv           ✓
│           ├── zips_2025_bat.csv           ✓
│           ├── zips_2025_pit.csv           ✓
│           └── metadata.json               ✓
├── baseball_dbt/
│   ├── dbt_project.yml                     ✓
│   └── models/
│       ├── staging/
│       │   └── stg_projections.sql         ✓
│       ├── core/
│       │   └── players_current_projections.sql ✓
│       └── marts/
│           ├── mart_mariners_roster.sql    ✓
│           ├── mart_team_projections.sql   ✓
│           └── mart_projection_comparison.sql ✓
├── scripts/
│   └── process/
│       └── load_projections.py             ✓
└── Documentation
    ├── FRAMEWORK.md                        ✓
    ├── DATABASE_SCHEMA.md                  ✓
    ├── PROJECTION_SYSTEM_DESIGN.md         ✓
    ├── EXPORT_GUIDE.md                     ✓
    └── PROGRESS_REPORT.md (this file)      ✓
```

## Next Time You Want to Work on This

1. **Quick start**: `sqlite3 baseball.db "SELECT * FROM mart_mariners_roster"`
2. **Add data**: Export salaries/prospects, update metadata.json, re-run loader
3. **Rebuild**: `uv run python scripts/process/load_projections.py && uv run dbt run --project-dir ./baseball_dbt --profiles-dir .`
4. **Query**: Any SQL against `baseball.db`
5. **Analyze**: Start building transaction scenarios!

## Summary

In 30 minutes, we built:
- Complete data pipeline (Python → SQLite → dbt)
- Loaded 25,000+ player projections
- Created analytics models
- Analyzed 2026 Mariners roster
- Discovered Julio and Cal are STARS 🌟

**Ready for**: Transaction logic, trade scenarios, and eventually a full web app!

**Still need**: Salary data, prospect rankings, rosters, free agent market

The foundation is SOLID. Next session we can start designing actual Mariners offseason scenarios!
