# Data Acquisition Plan

## Critical Path: Minimum Viable Dataset

To generate realistic transaction scenarios, we need this data **in priority order**:

### Priority 1: Current Rosters (All 30 Teams)
**What**: 40-man rosters with positions, ages
**Why**: Foundation for everything - can't make trades without knowing who's available
**Source**: FanGraphs Roster Resource or Baseball Reference
**Format**: CSV with columns: `player_name, team, position, age, mlb_service_time`
**Acquisition Method**:
- Option A: FanGraphs roster export (check if available)
- Option B: Scrape FanGraphs depth charts
- Option C: Use MLB Stats API

### Priority 2: 2026 Player Projections
**What**: WAR projections for all rostered players
**Why**: Core metric for evaluating transactions
**Source**: FanGraphs Steamer/ZiPS projections
**Format**: CSV with columns: `player_name, team, age, war_2026, pa/ip, wrc_plus/era_minus`
**Acquisition Method**:
- FanGraphs leaderboards → export to CSV
- Filter: All players, 2026 Steamer projections

### Priority 3: Salary Data (All 40-man players)
**What**: Current salaries, contract years, AAV
**Why**: Payroll constraints are critical for realism
**Source**: FanGraphs Roster Resource
**Format**: CSV with columns: `player_name, team, 2026_salary, years_remaining, aav, options`
**Acquisition Method**:
- FanGraphs team payroll pages
- Might need to scrape or manually compile

### Priority 4: Top Prospects (30 per team = ~900 total)
**What**: Prospect names, positions, FV grades, ETAs, rankings
**Why**: Essential for trade value calculation
**Source**: FanGraphs The Board, MLB Pipeline
**Format**: CSV with columns: `player_name, team, position, fv, eta, rank_overall, rank_org`
**Acquisition Method**:
- FanGraphs The Board (may need scraping)
- MLB Pipeline top 30s per team

### Priority 5: Free Agent Market (2025-26)
**What**: Available free agents with projected contracts
**Why**: Half of transactions will be FA signings
**Source**: MLB Trade Rumors, FanGraphs
**Format**: CSV with columns: `player_name, age, position, projected_years, projected_aav, qualifying_offer`
**Acquisition Method**:
- MLB Trade Rumors free agent list
- FanGraphs contract predictions

### Priority 6: Team Payrolls & Luxury Tax
**What**: Current payroll, luxury tax status, available budget
**Why**: Financial constraints determine feasibility
**Source**: FanGraphs, Spotrac
**Format**: CSV with columns: `team, current_payroll, luxury_tax_payroll, available_budget, over_tax`
**Acquisition Method**:
- FanGraphs payroll summary page per team

## Secondary Data (Nice to Have)

### Trade Value Estimates
**Source**: FanGraphs "Trade Value" series, custom calculation
**Use**: More nuanced trade balancing
**Format**: Add `trade_value` column to player projections

### Positional Adjustments
**Source**: FanGraphs positional adjustment constants
**Use**: More accurate WAR comparisons across positions
**Format**: JSON config file

### Team Needs Analysis
**Source**: Manual analysis, FanGraphs depth charts
**Use**: Guide realistic trade targets
**Format**: JSON per team: `{"SEA": {"needs": ["RF", "LHP"], "surplus": ["SP"]}}`

### Historical Transaction Comps
**Source**: Retrosheet, Baseball Reference
**Use**: Validate trade value ranges
**Format**: CSV of past trades with participants and perceived value

## Data Storage Structure

```
baseball/
├── data/
│   ├── raw/                          # Original downloaded files
│   │   ├── rosters_2025.csv
│   │   ├── projections_steamer_2026.csv
│   │   ├── salaries_2026.csv
│   │   ├── prospects_fangraphs.csv
│   │   ├── free_agents_2025_26.csv
│   │   └── team_payrolls.csv
│   │
│   ├── processed/                    # Cleaned, merged data
│   │   ├── players.json             # All players with full info
│   │   ├── teams.json               # All teams with rosters
│   │   ├── prospects.json
│   │   └── free_agents.json
│   │
│   └── reference/                    # Lookup tables
│       ├── team_codes.json          # SEA -> Seattle Mariners
│       ├── position_codes.json      # Position abbreviations
│       └── positional_adjustments.json
│
├── scripts/
│   ├── fetch/
│   │   ├── fetch_rosters.py
│   │   ├── fetch_projections.py
│   │   ├── fetch_salaries.py
│   │   ├── fetch_prospects.py
│   │   └── fetch_free_agents.py
│   │
│   ├── process/
│   │   ├── clean_data.py
│   │   ├── merge_player_data.py
│   │   └── calculate_trade_value.py
│   │
│   └── utils/
│       ├── scraper.py              # Generic web scraping utilities
│       └── fangraphs_api.py        # FanGraphs-specific helpers
│
└── scenarios/
    └── mariners/
        ├── scenario_01.json
        ├── scenario_02.json
        └── ...
```

## Acquisition Order & Timeline

### Session 1: Setup & Core Data (TODAY)
1. Build `scripts/utils/scraper.py` - reusable scraping functions
2. Build `scripts/fetch/fetch_projections.py` - get Steamer 2026 projections
3. Build `scripts/fetch/fetch_rosters.py` - get current rosters
4. **Output**: `data/raw/projections_steamer_2026.csv`, `data/raw/rosters_2025.csv`

### Session 2: Financial Data
1. Build `scripts/fetch/fetch_salaries.py` - team payroll pages
2. Build `scripts/fetch/fetch_free_agents.py` - FA market
3. **Output**: `data/raw/salaries_2026.csv`, `data/raw/free_agents_2025_26.csv`

### Session 3: Prospects
1. Build `scripts/fetch/fetch_prospects.py` - prospect rankings
2. **Output**: `data/raw/prospects_fangraphs.csv`

### Session 4: Data Processing
1. Build `scripts/process/clean_data.py` - standardize names, teams, positions
2. Build `scripts/process/merge_player_data.py` - create unified player objects
3. **Output**: `data/processed/players.json`, `data/processed/teams.json`

### Session 5: Mariners Analysis
1. Manual analysis of Mariners roster with complete data
2. Identify specific trade targets and FA fits
3. Generate first transaction scenarios

## Technical Considerations

### Web Scraping Best Practices
- Respect robots.txt
- Add delays between requests (2-3 seconds)
- Use user-agent headers
- Cache responses to avoid re-fetching
- Error handling for failed requests

### Data Quality Checks
- Name standardization (José vs Jose, Jr. vs Jr)
- Team code consistency (SEA vs. Mariners vs. Seattle)
- Position code standardization
- Missing data handling (projections for rookies, etc.)
- Duplicate detection

### Update Frequency
- Rosters: Weekly during offseason (trades, signings)
- Projections: Monthly (as systems update)
- Salaries: As transactions occur
- Prospects: After draft, midseason, post-season
- Free agents: Daily during hot stove

## Specific Data Source URLs

### FanGraphs
- Projections: `https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer`
- Depth Charts: `https://www.fangraphs.com/roster-resource/depth-chart?team={TEAM}`
- Payroll: `https://www.fangraphs.com/roster-resource/payroll/{TEAM}`
- Prospects: `https://www.fangraphs.com/prospects/the-board`

### MLB Trade Rumors
- Free Agents: `https://www.mlbtraderumors.com/2025/10/2025-26-mlb-free-agents.html`
- Team Pages: `https://www.mlbtraderumors.com/{team-name}`

### MLB Pipeline
- Team Top 30: `https://www.mlb.com/prospects/{team}`
- Top 100: `https://www.mlb.com/prospects`

### Baseball Reference
- Team Rosters: `https://www.baseball-reference.com/teams/{TEAM}/2025-roster.shtml`
- Salaries: `https://www.baseball-reference.com/teams/{TEAM}/2026-payroll.shtml`

### Retrosheet
- Transaction Database: `https://www.retrosheet.org/`
- Downloadable CSV files for historical data

## Next Action Items

1. **Decide**: Manual download vs automated scraping for initial dataset?
2. **Build**: Core scraping infrastructure (`scraper.py`)
3. **Fetch**: Start with projections and rosters (easiest to get)
4. **Validate**: Ensure data quality before moving forward
5. **Iterate**: Add more data sources as needed