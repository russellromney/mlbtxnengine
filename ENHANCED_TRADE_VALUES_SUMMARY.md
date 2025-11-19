# Enhanced Trade Values System - Complete

## What We Built

A comprehensive player valuation system that accounts for:
1. **Base surplus value**: (WAR × $8M) - Salary
2. **Position flexibility**: Bonus for players who can play multiple positions
3. **Prospect upside**: Bonus for players with elite prospect pedigree

## Data Sources Integrated

### 1. Fielding Data (FanGraphs)
- **Years**: 2022-2025
- **Records**: 6,462 player-position-seasons
- **Key metrics**: DRS, UZR, OAA, innings by position
- **Purpose**: Identify multi-position players

### 2. MLB Pipeline Prospect Rankings
- **Years**: 2015-2024
- **Records**: 25,030 prospect rankings
- **Key data**: Rank (1-100+), team, position, ETA
- **Purpose**: Track prospect pedigree over time

### 3. FanGraphs Prospect Rankings ("The Board")
- **Years**: 2017-2025 (including midseason)
- **Records**: 5,719 prospect rankings
- **Key data**: FV (Future Value 40-80), tool grades, risk tier
- **Purpose**: Detailed scouting grades and consensus rankings

## Bonus Structure

### Position Flexibility Bonus
```
4+ positions: +$5M
3 positions:  +$3M
2 positions:  +$2M
1 position:   $0
```

Minimum: 100 innings per position to qualify

### Prospect Upside Bonus
```
Base Value by Tier:
- Elite (Rank ≤10, FV ≥60):   100 points
- High (Rank ≤25, FV ≥55):     75 points
- Solid (Rank ≤50, FV ≥50):    50 points
- Moderate (Rank ≤100, FV ≥45): 25 points

Time Decay: points × e^(-0.3 × years_since_ranked)
Dollar Value: points × $100K

5-year window: Only rankings from last 5 years count
```

## Top 20 Trade Assets (Enhanced)

| Player | Team | Base | Flex | Upside | **Total** | Tier |
|--------|------|------|------|--------|----------|------|
| Paul Skenes | PIT | $45M | $0M | $4M | **$49M** | Elite |
| Gunnar Henderson | BAL | $44M | $0M | $4M | **$48M** | Elite |
| Tarik Skubal | DET | $46M | $0M | $0M | **$46M** | Elite |
| Bobby Witt Jr. | KCR | $36M | $0M | $3M | **$39M** | Elite |
| Elly De La Cruz | CIN | $35M | $0M | $4M | **$39M** | Elite |
| Junior Caminero | TBR | $33M | $0M | $5M | **$38M** | Elite |
| Jackson Merrill | SDP | $29M | $0M | $5M | **$34M** | High |
| William Contreras | MIL | $33M | $0M | $0M | **$34M** | High |
| Cristopher Sánchez | PHI | $34M | $0M | $0M | **$34M** | High |
| **Wyatt Langford** | TEX | $25M | **$2M** | **$5M** | **$33M** | High |
| **Cal Raleigh** | **SEA** | $32M | $0M | $0M | **$32M** | High |
| Masyn Winn | STL | $28M | $0M | $4M | **$32M** | High |
| Zach Neto | LAA | $28M | $0M | $2M | **$31M** | High |
| Pete Crow-Armstrong | CHC | $26M | $0M | $4M | **$30M** | High |
| Dylan Cease | FA | $29M | $0M | $0M | **$29M** | High |
| Nick Kurtz | ATH | $24M | $0M | $5M | **$29M** | High |
| Maikel Garcia | KCR | $27M | $0M | $2M | **$29M** | High |
| Kyle Tucker | FA | $29M | $0M | $0M | **$29M** | High |
| Adley Rutschman | BAL | $26M | $0M | $3M | **$29M** | High |
| Cole Ragans | KCR | $29M | $0M | $0M | **$29M** | High |

**Wyatt Langford** is the perfect example - plays 2 positions AND has elite prospect pedigree ($7M total boost!).

## Mariners Top Assets (Enhanced)

| Player | WAR | Salary | Base | Flex | Upside | **Total** | Notes |
|--------|-----|--------|------|------|--------|----------|-------|
| Cal Raleigh | 5.6 | $12M | $32M | $0M | $0M | **$32M** | Elite catcher, no bonuses |
| Bryan Woo | 3.3 | - | $26M | $0M | $0M | **$26M** | Pre-arb pitcher |
| Logan Gilbert | 3.2 | - | $25M | $0M | $0M | **$25M** | Former #16 prospect |
| George Kirby | 3.2 | - | $25M | $0M | $0M | **$25M** | Former #18 prospect |
| Julio Rodríguez | 5.6 | $20M | $24M | $0M | $0M | **$24M** | CF only, no flex |
| Randy Arozarena | 1.9 | - | $15M | $0M | **$2M** | **$17M** | Former FV 60 |
| **Cole Young** | 1.2 | - | $10M | $0M | **$3M** | **$13M** | FV 50, high upside |
| Bryce Miller | 1.4 | - | $11M | $0M | $0M | **$11M** | Pre-arb pitcher |
| Ben Williamson | 1.2 | - | $10M | $0M | $0M | **$10M** | Solid contributor |
| **Harry Ford** | 0.7 | - | $6M | $0M | **$3M** | **$9M** | FV 50 catcher prospect |
| **Colt Emerson** | 0.4 | - | $3M | $0M | **$3M** | **$7M** | FV 50 SS prospect |
| **Luke Raley** | 0.5 | - | $4M | **$2M** | $0M | **$5M** | Multi-position utility |

## Key Insights

### 1. Mariners Lack Position Flexibility
- **Luke Raley** is the ONLY Mariner with a position flexibility bonus (2 positions: 1B, RF)
- Compare to league leaders like Willi Castro (5 positions) or Dylan Moore (4 positions)
- **Opportunity**: Target multi-position players in trades/FA

### 2. Mariners Have Strong Prospect Depth
- **3 prospects with High Upside**: Cole Young, Harry Ford, Colt Emerson (all FV 50)
- Randy Arozarena adds Moderate Upside as former elite prospect
- Strong pipeline to maintain competitive window

### 3. Pitching Staff is Underrated
- Woo, Gilbert, Kirby all $25M+ in value despite no prospect bonuses
- Pre-arb status = pure surplus value
- This is the core to build around

### 4. Examples of Value Boosts

**Biggest Prospect Upside Gainers**:
- Junior Caminero: +$5M (Elite prospect)
- Jackson Merrill: +$5M
- Wyatt Langford: +$5M
- Paul Skenes: +$4M
- Gunnar Henderson: +$4M

**Multi-Position Value Add**:
- Wyatt Langford: +$2M (2 positions)
- Luke Raley (SEA): +$2M (2 positions)
- Potential targets: Dylan Moore (4 pos), Willi Castro (5 pos)

## dbt Models Created

### Staging Layer
- `stg_fielding.sql` - Clean fielding data (100+ innings filter)
- `stg_prospects_mlb.sql` - MLB Pipeline rankings
- `stg_prospects_fg.sql` - FanGraphs rankings with tool grades
- `stg_prospects_unified.sql` - Merged prospect data

### Core Layer
- `core_player_positions.sql` - Position flexibility scores
- `core_prospect_history.sql` - Prospect upside with time decay

### Marts Layer
- `mart_trade_values_enhanced.sql` - Complete enhanced valuations

## Query Examples

### Find multi-position players
```sql
SELECT
    player_name,
    team,
    positions_played,
    position_detail,
    flexibility_tier
FROM core_player_positions
WHERE season = 2024
  AND positions_played >= 3
ORDER BY positions_played DESC, flexibility_score DESC;
```

### Find players with untapped prospect upside
```sql
SELECT
    player_name,
    best_prospect_tier,
    prospect_upside_score,
    prospect_upside_value,
    upside_tier
FROM core_prospect_history
WHERE prospect_upside_score >= 30  -- High upside
ORDER BY prospect_upside_score DESC;
```

### Mariners enhanced values
```sql
SELECT
    player_name,
    war,
    surplus_value,
    position_flex_bonus,
    prospect_upside_bonus,
    adjusted_surplus_value,
    adjusted_trade_value_tier
FROM mart_trade_values_enhanced
WHERE team = 'SEA'
ORDER BY adjusted_surplus_value DESC;
```

## Files Created This Session

```
scripts/
├── process/
│   ├── load_fielding.py           ✅ Loads fielding data 2022-2025
│   ├── load_prospects.py          ✅ Loads MLB Pipeline data
│   └── load_fg_prospects.py       ✅ Loads FanGraphs prospect data
└── fetch/
    └── fetch_prospects.py          ✅ Fetches from MLB Stats API

baseball_dbt/models/
├── staging/
│   ├── stg_fielding.sql           ✅ Fielding staging
│   ├── stg_prospects_mlb.sql      ✅ MLB Pipeline staging
│   ├── stg_prospects_fg.sql       ✅ FanGraphs staging
│   └── stg_prospects_unified.sql  ✅ Unified prospects
├── core/
│   ├── core_player_positions.sql  ✅ Position flexibility
│   └── core_prospect_history.sql  ✅ Prospect upside
└── marts/
    └── mart_trade_values_enhanced.sql ✅ Enhanced valuations

data/raw/
├── fielding/ (4 CSVs, 2022-2025)
└── prospects/ (1 JSON + 15 CSVs, 2015-2025)

Documentation:
├── POSITIONAL_AND_PROSPECT_PLAN.md
├── SESSION_3_PROGRESS.md
└── ENHANCED_TRADE_VALUES_SUMMARY.md (this file)
```

## Next Steps

### Immediate
1. **Test multi-position targeting**: Which available FA/trade targets have 3+ position flexibility?
2. **Prospect upside decay analysis**: Are we overvaluing aging prospects?
3. **Position scarcity multipliers**: Should C, SS, CF get extra bonuses?

### Future Enhancements
1. **Defense quality threshold**: Should we require positive UZR to count as "can play" position?
2. **MLB Pipeline tool grades**: Find correct API endpoint for scouting grades
3. **Historical prospect accuracy**: How often do FV 60 prospects actually pan out?
4. **Trade matching engine**: Use enhanced values to propose realistic trades

## Conclusion

The enhanced trade values system now accounts for:
- ✅ Base performance (WAR projections)
- ✅ Contract value (surplus value calculation)
- ✅ Position flexibility (multi-position bonus)
- ✅ Prospect upside (time-decayed bonus)

This gives us a more complete picture of player value that accounts for both current production AND future potential/versatility.

**Mariners-specific insight**: The team has strong pitching assets and promising prospects, but lacks position flexibility in their MLB roster. Targeting versatile defenders like Dylan Moore or Willi Castro could add significant value.
