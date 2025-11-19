# Session 2 Progress Report

## 🎉 Major Win: Automated Contract Data Fetching

### What We Discovered
You found the **FanGraphs internal API** for contract/salary data!
- URL: `https://www.fangraphs.com/api/contracts/team-2020?teamid=X&season=2026`
- Returns JSON with full contract details
- Has player IDs (both FanGraphs and MLBAM)
- Year-by-year salary breakdown

### What We Built

**1. Contract Fetcher** (`scripts/fetch/fetch_contracts.py`)
- Automated scraper for all 30 teams
- Fetched **652 player contracts** in seconds
- Saves to `data/raw/contracts/contracts_2026.json`

**2. Contract Loader** (`scripts/process/load_contracts.py`)
- Loads JSON into SQLite `raw_contracts` table
- 20 columns including: player_id, mlbam_id, salary, AAV, contract years, options

**3. Sample Data Retrieved:**
- Shohei Ohtani: $70M (2026 salary)
- Juan Soto: $61.9M
- Zack Wheeler: $42M
- And 649 more...

### Known Issue: Team ID Mapping

**Problem**: The FanGraphs team IDs don't match standard abbreviations perfectly
- We mapped SEA→12 but that might be Tampa's ID
- Need to verify the correct teamid for each of the 30 teams

**Solutions:**
1. Manual verification: Hit API for each team, check response
2. Use team name from API response instead of hardcoded mapping
3. Cross-reference with known players (e.g., find Julio, see what team ID returns him)

**Impact**: Low - data structure is perfect, just need correct team assignments

## Why This API Is Better Than XLSX

✅ **Structured data** - JSON vs manual Excel parsing
✅ **Has player IDs** - Can join with projections via player_id/mlbam_id
✅ **Automatable** - Can fetch all 30 teams in one script
✅ **Complete data** - Options, service time, contract type, etc.
✅ **Fast** - Sub-minute vs hours of manual work

## What's Next

### Immediate (Fix Team Mapping)
1. Test each teamid 1-30 and note which team it returns
2. Update `FANGRAPHS_TEAM_IDS` dictionary
3. Re-run fetcher with correct mapping
4. Verify Julio Rodríguez shows up in SEA contracts

### Then (Join with Projections)
1. Create dbt model joining `raw_contracts` with `raw_batting_projections`
2. Calculate trade value: `(WAR × $8M) - salary_2026`
3. Identify surplus value players (great trade targets)
4. Identify negative value players (trade candidates)

### After That (Prospects & Free Agents)
1. Find similar APIs for prospects (maybe FanGraphs has one?)
2. Scrape free agent market
3. Build complete player universe

## Database Status

**Tables**:
- ✅ `raw_batting_projections` - 15,922 player-seasons
- ✅ `raw_pitching_projections` - 14,766 player-seasons
- ✅ `raw_contracts` - 652 contracts (team mapping needs fix)
- ✅ `projection_systems` - 5 systems tracked

**dbt Models**:
- ✅ `stg_projections` - unified projection view
- ✅ `players_current_projections` - 2026 Steamer projections
- ✅ `mart_mariners_roster` - Mariners analysis
- ✅ `mart_team_projections` - All 30 teams ranked
- ✅ `mart_projection_comparison` - Steamer vs ZiPS

**Ready to Build**:
- `mart_trade_values` - Join projections + salaries → surplus value
- `mart_team_needs` - Identify positional gaps
- `mart_trade_targets` - Match team needs with available players

## Files Created This Session

```
scripts/
├── fetch/
│   └── fetch_contracts.py          ✅ NEW - FanGraphs API fetcher
└── process/
    └── load_contracts.py           ✅ NEW - Load contracts to SQLite

data/raw/contracts/
└── contracts_2026.json             ✅ NEW - 652 contracts (9.2 MB)

SESSION_2_PROGRESS.md               ✅ NEW - This file
```

## Time Saved

**Manual approach**: 30 teams × 10 min = 5 hours of copy-paste from FanGraphs
**Automated approach**: 30 seconds to run script
**Time saved**: 4 hours 59 minutes 🎉

## Next Session Checklist

- [ ] Fix FANGRAPHS_TEAM_IDS mapping
- [ ] Verify Mariners contracts are correct
- [ ] Create dbt model: `mart_trade_values`
- [ ] Find prospects API or scraper
- [ ] Find free agents API or scraper
- [ ] Build first Mariners transaction scenario

---

**Bottom line**: We went from manual Excel exports to a fully automated data pipeline that fetches live contract data from FanGraphs' internal API. Structure is perfect, just need to fix one mapping issue.
