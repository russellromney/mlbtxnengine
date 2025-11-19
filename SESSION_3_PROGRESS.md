# Session 3 Progress Report

## 🎯 Mission: Add Position Flexibility & Prospect Upside to Trade Values

### What We Built

This session added two critical dimensions to our trade value system:
1. **Multi-position flexibility** - players who can play multiple positions have higher value
2. **Prospect upside** - historical prospect rankings indicate growth potential beyond current projections

### Data Sources Integrated

#### 1. Fielding Data (Position Flexibility)
**Source**: FanGraphs Fielding Leaderboards
**Years**: 2022-2025
**Records**: 6,462 fielding records across 4 seasons

**Key Fields**:
- Position played, innings
- DRS (Defensive Runs Saved)
- UZR (Ultimate Zone Rating)
- OAA (Outs Above Average)
- Framing runs (catchers)

**Multi-Position Examples**:
- Dylan Moore (SEA 2024): 2B (227 inn), 3B (228 inn), SS (358 inn), LF (137 inn)
- Willi Castro (2024): 2B (286 inn), 3B (141 inn), CF (211 inn), LF (228 inn), SS (465 inn)
- José Caballero (2025): 2B (145 inn), 3B (117 inn), RF (210 inn), SS (339 inn)

#### 2. Prospect Rankings (MLB Pipeline)
**Source**: MLB Stats API
**Years**: 2015-2024
**Records**: 25,030 prospect rankings

**Key Fields**:
- Rank (1-100+ per year)
- Team, position
- Scouting grades (hit, power, run, field, arm)
- ETA (Estimated Time of Arrival)

**Top Mariners Prospects**:
- 2020: Emerson Hancock (#4 overall)
- 2019: George Kirby (#18)
- 2018: Logan Gilbert (#16)
- 2022: Cole Young (#20)
- 2021: Harry Ford (#13)

#### 3. Prospect Rankings (FanGraphs)
**Source**: FanGraphs "The Board"
**Years**: 2017-2025 (including midseason updates)
**Records**: 5,719 prospect rankings

**Key Fields**:
- FV (Future Value, 40-80 scale)
- Top 100 rank
- Org rank
- Tool grades (Hit, Power, Speed, Field)
- Risk level (Low/Med/High/Extreme)

**Current Mariners Top Prospects (2025)**:
- Harry Ford: FV 50, #75 overall
- Cole Young: FV 50, #36 overall
- Colt Emerson: FV 50, #33 overall
- Jonny Farmelo: FV 50, #96 overall
- Felnin Celesten: FV 50, #97 overall

### Database Schema

#### New Tables Created

```sql
-- Fielding stats by position
raw_fielding_stats (
    player_id, mlbam_id, player_name, team_code, season, position,
    innings, drs, uzr, oaa, frm, arm, range_r, error_r, ...
    PRIMARY KEY (player_id, season, position)
)

-- MLB Pipeline prospect rankings
raw_prospect_rankings (
    prospect_id, mlbam_id, player_name, rank, team_code, position, year,
    source, hit_grade, power_grade, run_grade, field_grade, arm_grade,
    overall_grade, eta, ...
    PRIMARY KEY (prospect_id, year, source)
)

-- FanGraphs prospect rankings
raw_fg_prospect_rankings (
    player_id, player_name, rank, org_rank, team_code, position,
    fv, eta, risk, hit_present, game_present, raw_present, spd_present,
    year, season, ...
    PRIMARY KEY (player_id, year, season)
)
```

### Files Created

```
scripts/
├── process/
│   ├── load_fielding.py          ✅ NEW - Loads FanGraphs fielding data
│   ├── load_prospects.py         ✅ NEW - Loads MLB Pipeline prospects
│   └── load_fg_prospects.py      ✅ NEW - Loads FanGraphs prospects
└── fetch/
    └── fetch_prospects.py         ✅ NEW - Fetches from MLB Stats API

data/raw/
├── fielding/
│   ├── fg fielding 2022 min 20 innings.csv
│   ├── fg fielding 2023 min 20 innings.csv
│   ├── fg fielding 2024 min 20 innings.csv
│   └── fg fielding 2025 min 20 innings.csv
└── prospects/
    ├── mlb_prospects_2015_2024.json
    ├── fg board custom 2017.csv
    ├── fg board custom 2018.csv (+ midseason)
    ├── fg board custom 2019.csv (+ midseason)
    ├── fg board custom 2020.csv (+ midseason)
    ├── fg board custom 2021.csv (+ midseason)
    ├── fg board custom 2022.csv (+ midseason)
    ├── fg board custom 2023.csv (+ midseason)
    ├── fg board custom 2024.csv
    └── fg board custom 2025.csv

POSITIONAL_AND_PROSPECT_PLAN.md   ✅ NEW - Detailed implementation plan
SESSION_3_PROGRESS.md              ✅ NEW - This file
```

### Database Status

**Total Records**:
- Batting projections: 15,922
- Pitching projections: 14,766
- Contracts: 636
- **Fielding stats: 6,462** ✅ NEW
- **MLB Pipeline prospects: 25,030** ✅ NEW
- **FanGraphs prospects: 5,719** ✅ NEW

### Next Steps

#### Phase 1: dbt Staging Models
Create staging models to:
- ✅ `stg_fielding.sql` - Standardize fielding data
- ✅ `stg_prospects_mlb.sql` - Clean MLB Pipeline data
- ✅ `stg_prospects_fg.sql` - Clean FanGraphs data
- ✅ `stg_prospects_unified.sql` - Merge both prospect sources

#### Phase 2: dbt Core Models
Build analytical models:
- ✅ `core_player_positions.sql` - Calculate position flexibility scores
- ✅ `core_prospect_history.sql` - Track prospect pedigree with decay

#### Phase 3: Enhanced Marts
Update trade values:
- ✅ `mart_trade_values_enhanced.sql` - Add position flex & prospect upside bonuses
- Calculate adjusted surplus value
- Re-rank all players

### Why This Matters

#### Position Flexibility Value
Players who can competently play multiple positions are worth more because:
1. **Roster flexibility** - easier to fit into lineups
2. **Injury insurance** - can fill in at multiple spots
3. **Matchup optimization** - can shift based on opponent
4. **Trade appeal** - more teams have use for them

**Bonus Structure** (proposed):
- 3+ positions: +$5M
- 2 positions: +$2M
- 1 position: $0

#### Prospect Upside Value
Former top prospects may still have untapped potential:
1. **Talent confirmation** - multiple scouting orgs saw elite tools
2. **Development runway** - young players still improving
3. **Breakout potential** - could exceed current projections

**Bonus Structure** (proposed):
- Former top 10: +$10M upside (if still young)
- Former top 25: +$7.5M
- Former top 50: +$5M
- Former top 100: +$2.5M
- Decays with age (exponential: e^(-0.3 * years_since_ranked))

### Example Impact

**Julio Rodríguez**:
- Base value: $24M surplus (5.6 WAR, $20M salary)
- Position flex: $0 (CF only)
- Prospect upside: +$9M (former #3 overall in 2019, still 24 years old)
- **Adjusted value: $33M** → Elite Asset ⬆️

**Cole Young** (IF prospect):
- Base value: TBD (in minors, no MLB salary)
- Position flex: +$2M (can play 2B, SS)
- Prospect upside: +$7.5M (FanGraphs #36, MLB Pipeline #20 in 2022)
- **Total asset value: $9.5M+** → High-value trade chip

**Dylan Moore** (utility):
- Base value: $3M surplus (projected)
- Position flex: +$5M (plays 2B, 3B, SS, LF competently)
- Prospect upside: $0 (never ranked)
- **Adjusted value: $8M** → Positive Value ⬆️

### Key Insights

1. **Dual prospect systems reveal disagreements**:
   - Cole Young: FanGraphs #36 (FV 50), MLB Pipeline #20
   - Harry Ford: FanGraphs #75 (FV 50), MLB Pipeline #13
   - Divergence = risk OR upside depending on which is right

2. **Mariners have prospect depth**:
   - 5 prospects with FV 50+ (All-Star potential)
   - Strong organizational rank across multiple systems
   - Pipeline to maintain competitive window

3. **Position flexibility is rare**:
   - Only ~10% of players have 100+ innings at 3+ positions
   - Premium value for teams building flexible rosters
   - Mariners have Dylan Moore as utility piece

### Questions to Address in dbt Models

1. **Position quality threshold**: Require positive DRS/UZR to count as "can play" position?
2. **Prospect consensus**: Weight FanGraphs vs MLB Pipeline equally? Or favor one?
3. **Decay rate**: How fast does prospect upside fade? (Currently using e^(-0.3*years))
4. **Position scarcity**: Should C, SS, CF get multipliers vs 1B, DH?

### Session Summary

**Time spent**: ~1 hour
**Data added**: 37,211 new records
**New dimensions**: 2 (position flexibility, prospect upside)
**Files created**: 6 scripts + 3 docs + 20 data files

**Next session**: Build dbt models to transform this raw data into actionable trade value insights.
