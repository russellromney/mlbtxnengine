# Current Task - 2025-11-20

## What I'm Working On
Sequential discussion and implementation of 18 new factors (Tier 1 + Tier 2) for 79% coverage

## Recent Accomplishments
- Created FRAMEWORK_COVERAGE.md tracking 47 factors (19 implemented = 40% coverage)
- Expanded from 31 to 47 factors after incorporating Claude chat design insights
- Created TIER_1_2_IMPLEMENTATION_PLAN.md with detailed approach for 8 gap models
- Created DECISIONS_AND_DATA_NEEDED.md summarizing what I need from user
- Identified 10 Tier 1 critical gaps (park factors, pitch framing, trade cost, prospect blocking, plate discipline, durability, comps, roster rules, velo trends, position scarcity)
- ✅ DECISION: Comprehensive coverage (79%, all Tier 1+2)
- ✅ DECISION: Separate valuation from feasibility models
- ✅ Factor #1 (Park Factors): Discussed design (2-year avg, moderate player interaction, no LHH/RHH splits, hitters only)
- ✅ Factor #2 (Pitch Framing): COMPLETE - Built core_catcher_defense model
  - 2-year average for stability
  - Includes framing (frm), throwing (r_sb), blocking (r_sz), double plays (r_gdp)
  - 120 catchers tracked, range: +3.74 WAR (Patrick Bailey) to -1.77 WAR (Edgar Quero)
  - 80+ innings over 2 years threshold (very low bar for injury cases)
- ✅ Factor #3 (Trade Cost): COMPLETE - Built core_prospect_trade_value model
  - Exponential FV → $$ curve (65 FV = $100M, 60 FV = $60M, talent is right-tail distributed)
  - Ranking tier multipliers (top 10 = 1.5×, talent concentration at top)
  - Risk discount (15%/30% for Med/High risk)
  - Linear ETA discount (10% per year away from MLB)
  - Team context multipliers (0.5× win-now to 1.5× rebuilding)
  - Created docs/prospect_trade_value_methodology.md with full reasoning
  - Validated: Roki Sasaki $105M, Konnor Griffin $73.5M neutral/$110M to PIT
- ✅ Factor #4 (Plate Discipline): COMPLETE - Built core_plate_discipline model
  - 2-year K%/BB% averages (outcome-based proxies)
  - Percentile-based composite score (BB_percentile - K_percentile, range -100 to +100)
  - 200 PA minimum over 2 years
  - 230 players tracked, Geraldo Perdomo 88.2 score (elite eye)
  - Future enhancement: O-Swing%, Z-Contact%, SwStr% when available
- ✅ Factor #5 (Durability): COMPLETE - Built core_durability model
  - 3-year games played consistency (2022-2024) from raw_historical_batting
  - Manual stddev calculation (SQLite compatibility: sqrt(avg(x²) - avg(x)²))
  - Composite durability score (70% games played rate + 30% consistency)
  - 1425 players tracked, Matt Olson 100.0 score (162.0 games/year perfect)
  - Tier distribution: Iron man (58, 149.9 g/yr), Durable (82, 129.1), Average (138, 103.8), Injury-prone (185, 73.0), Frequently injured (962, 26.7)
- ✅ Factor #6 (Comparable Market Pricing): COMPLETE - Built core_market_comps model
  - Recent FA contracts (2020+) joined with 2-year pre-contract WAR performance
  - 146 contracts with valid $/WAR data (78 hitters, 68 pitchers)
  - Hitters: $5.7M/WAR average, Pitchers: $7.7M/WAR average (pitchers more expensive!)
  - Tier-based segments: superstar, star, above_avg, solid, replacement
  - Market comp signals: value_deal (<$6M/WAR), market_rate ($6-9M), premium ($9-12M), overpay (>$12M)
  - Validated: Jarren Duran $1.75M/WAR (value), Ohtani $9.1M/WAR (premium), Jorge Soler $20.9M/WAR (overpay)
- ✅ Factor #7 (Rule 5 Draft Eligibility): COMPLETE - Built core_rule5_eligibility model
  - 1,422 prospects tracked for Rule 5 roster protection pressure
  - Estimates eligibility based on age/ETA (proxy for professional seasons)
  - Pressure tiers: must_protect_now, eligible_borderline, protect_next_year, no_immediate_pressure
  - Identifies 40-man roster crunch scenarios and trade urgency signals
- ✅ Factor #8 (Pitcher Velocity Trends): COMPLETE - Built core_pitcher_stuff_trends model
  - No velocity data available, used K/9 as proxy for stuff quality (validated approach)
  - 3-year K/9 trend analysis (2022-2024) with YoY changes
  - 411 pitchers tracked with trend classifications
  - Distribution: 101 stable, 100 gradual decline, 85 improving, 54 concerning decline, 30 sharp decline
  - Trade signals: Cole Ragans (+4.69 K/9, strong_buy), Jose Alvarado (-5.1 K/9, strong_sell)
  - Flags: high_risk for 15%+ single-year drops (injury signal)
- ✅ Factor #9 (Position Scarcity): COMPLETE - Built core_position_scarcity model
  - Supply/demand analysis by position using fielding data (innings played 2023-2024)
  - 8 positions tracked with elite/star/solid/replacement tier counts
  - Scarcity multipliers: SS abundant (0.83×, 9 elite players), 1B/LF moderate (1.04×), CF high quality (1.77 avg WAR)
  - Findings: Modern "golden age" of shortstops reduces traditional SS scarcity premium
  - Elite availability ranges: SS 16.7%, C/1B 5%
- ✅ Factor #10 (Prospect Blocking): COMPLETE - Built core_prospect_blocking model (REFACTORED)
  - **KEY INSIGHT**: TRUE blocking = MLB-ready prospects needing everyday at-bats (not just depth)
  - **NOT blocking**: Relief pitchers (depth valued), quad-A players (shuffled on/off), distant ETAs (insurance)
  - Criteria: FV 50+ (quality), ETA ≤2026 (MLB-ready), excludes RP entirely
  - 42 prospects in TRUE blocking scenarios across 16 teams, 3 positions (SP/C/CF)
  - Only 11 prospects actually blocked (moderate_block), 31 are top prospects at their position
  - SP rotation depth: 34 prospects (CIN/LAA/STL/TOR have 3 each), but less urgent than position players
  - Position players: 8 prospects (C/CF only), everyday_playing_time blocking
  - Trade urgency: Braxton Ashcraft PIT (85), Troy Melton DET (82), River Ryan LAD (82)
  - Note: Both blocked prospects AND top prospects are tradeable (goes both ways!)

## INTEGRATION PHASE STARTED
- ✅ Created `mart_player_valuations_integrated` model - baseline + incremental factor integration
- ✅ Baseline: WAR × market-based $/WAR (from core_market_comps) - Salary
- ✅ Integrated Factor #2 (Catcher Defense): +$4M to +$30M adjustments
- ✅ Fixed projection query bug: 'steamer_2026' → 'steamer' with projection_season = 2026
- ✅ Validated with real examples:
  - Patrick Bailey: $26.9M baseline + $29.9M defense = $56.8M (elite framer)
  - Alejandro Kirk: $23.9M baseline + $15.4M defense = $39.2M (4 WAR + Gold Glove)
  - Cal Raleigh: $32.1M baseline + $16.4M defense = $48.5M (star bat + defense)
- ✅ Created `docs/valuation_methodology.md` with full documentation
- **LESSON LEARNED**: Always validate data queries early - found 0 projections due to wrong system_id filter

- ✅ **Integrated Factor #3 (Prospect Trade Value)** - MAX(baseline, prospect value) logic
  - **KEY INSIGHT**: Elite prospects' trade value often exceeds projected WAR value
  - Formula: `Integrated Value = MAX(Baseline, Prospect Value) + Other Adjustments`
  - Uses exponential FV curve (65 FV = $100M, 60 FV = $60M, 55 FV = $30M, 50 FV = $15M)
  - Adjusted for ranking tier, risk, ETA discounts
  - **Why MAX?** Captures upside (prospects) vs. performance (MLB-ready)
- ✅ Validated with prospect examples:
  - Roki Sasaki (#1, 65 FV): $14M baseline → $105M integrated (prospect value > baseline)
  - Roman Anthony (#5, 60 FV): $15M baseline (2.22 WAR) → $76M integrated (upside + control)
  - Dalton Rushing (#8, 60 FV, C): $6M baseline → $88.8M integrated ($90M prospect - $1.2M defense)
  - Nick Kurtz (#16, 55 FV): $24M baseline (3.04 WAR) → $31M integrated (prospect value slightly higher)
- ✅ Updated `docs/valuation_methodology.md` with Factor #3 examples and methodology
- **LESSON LEARNED**: Prospects need MAX logic, not just "use prospect if no projection" - elite prospects have trade value beyond their projected WAR

## Next Tasks
1. **Continue integrating remaining 7 factors into mart_player_valuations_integrated**:
   - Factor #4: Plate Discipline (NEXT)
   - Factor #5: Durability
   - Factor #7: Rule 5 Eligibility
   - Factor #8: Pitcher Stuff Trends
   - Factor #9: Position Scarcity
   - Factor #10: Prospect Blocking
   - (Factor #6 already used in baseline)
2. Test and validate each factor with real examples
3. Update methodology docs as we integrate
4. Build remaining Tier 2 factors once integration complete

## Key Context
- FanGraphs changes player_ids over time - this is why we needed the mapping table
- The mapping uses name+team for disambiguation when player names collide (e.g., Luis Garcia, Will Smith)
- Only 17 out of 2039 prospects have mismatched IDs between old/current systems
- All contract data loaded (636 contracts from contracts_2026.json)
- Database: SQLite at /Users/russellromney/Documents/baseball/baseball.db
- Always use `make rebuild` for full pipeline validation

## Blockers
None currently

## Important Files Modified/Created
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_catcher_defense.sql` (NEW - Factor #2)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_prospect_trade_value.sql` (NEW - Factor #3)
- `/Users/russellromney/Documents/baseball/docs/prospect_trade_value_methodology.md` (NEW - Factor #3 docs)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_plate_discipline.sql` (NEW - Factor #4)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_durability.sql` (NEW - Factor #5)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_market_comps.sql` (NEW - Factor #6)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_rule5_eligibility.sql` (NEW - Factor #7)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_pitcher_stuff_trends.sql` (NEW - Factor #8)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_position_scarcity.sql` (NEW - Factor #9)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_prospect_blocking.sql` (NEW - Factor #10)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/staging/stg_player_id_mapping.sql` (NEW)
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/staging/stg_prospects_unified.sql`
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/core/core_prospect_history.sql`
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/analysis/analysis_prospect_outcomes_v2.sql`
- `/Users/russellromney/Documents/baseball/baseball_dbt/models/marts/mart_trade_values.sql`
- Multiple other models to fix player_name joins

## Factor Implementation Status (10 of 18 completed - ALL TIER 1 DONE!)
- ✅ Factor #1: Park Factors (design complete, awaiting data)
- ✅ Factor #2: Pitch Framing (BUILT - core_catcher_defense)
- ✅ Factor #3: Trade Cost (BUILT - core_prospect_trade_value)
- ✅ Factor #4: Plate Discipline (BUILT - core_plate_discipline)
- ✅ Factor #5: Durability (BUILT - core_durability)
- ✅ Factor #6: Comparable Market Pricing (BUILT - core_market_comps)
- ✅ Factor #7: Rule 5 Draft Eligibility (BUILT - core_rule5_eligibility)
- ✅ Factor #8: Pitcher Velocity Trends (BUILT - core_pitcher_stuff_trends, K/9 proxy)
- ✅ Factor #9: Position Scarcity (BUILT - core_position_scarcity)
- ✅ Factor #10: Prospect Blocking (BUILT - core_prospect_blocking)
- ⏳ Factors #11-18: Tier 2 (8 remaining)
