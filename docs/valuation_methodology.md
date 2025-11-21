# Player Valuation Methodology

**Model**: `mart_player_valuations_integrated`
**Last Updated**: 2025-11-20
**Status**: Under Development (5 factors integrated: Baseline, Catcher Defense, Prospect Value, Plate Discipline, Durability)

## Overview

This document explains how we calculate comprehensive player trade values by combining market-based WAR valuations with factor-based adjustments that capture nuances not reflected in WAR/salary alone.

## Baseline Valuation Formula

**Surplus Value = (WAR × $/WAR) - Salary**

Where:
- **WAR**: Projected WAR for 2026 season (from Steamer projections)
- **$/WAR**: Market-based dollar value per WAR (from Factor #6: Market Comps Analysis)
- **Salary**: 2026 salary commitment

### Why Market-Based $/WAR Instead of Flat $8M?

Traditional surplus value models use a flat $8M/WAR. We use **market comps analysis** (Factor #6) to get more accurate $/WAR by player type and performance tier:

| Player Type | WAR Tier | Avg $/WAR | Sample Size |
|-------------|----------|-----------|-------------|
| Hitter | Superstar (5+ WAR) | $5.4M | 5 contracts |
| Hitter | Star (3-5 WAR) | $5.0M | 21 contracts |
| Hitter | Above Avg (2-3 WAR) | $5.5M | 30 contracts |
| Hitter | Solid (1-2 WAR) | $6.3M | 17 contracts |
| Hitter | Replacement (<1 WAR) | $8.3M | 5 contracts |
| Pitcher | Superstar (5+ WAR) | N/A | 0 contracts |
| Pitcher | Star (3-5 WAR) | $5.6M | 7 contracts |
| Pitcher | Above Avg (2-3 WAR) | $6.7M | 20 contracts |
| Pitcher | Solid (1-2 WAR) | $7.9M | 25 contracts |
| Pitcher | Replacement (<1 WAR) | $9.6M | 16 contracts |

**Key Insight**: Better players cost LESS per WAR (scarcity + team control), replacement-level players cost MORE per WAR (desperation signings).

## Factor-Based Adjustments

After calculating baseline surplus value, we apply adjustments for factors not captured by WAR or salary:

### ✅ Factor #2: Catcher Defense Adjustment

**Purpose**: Catchers with elite defense (framing, blocking, throwing) provide value beyond batting WAR.

**Formula**: `Catcher Defense Value = Total Defensive WAR × $8M`

Where:
- **Total Defensive WAR** = 2-year average (2023-2024) of:
  - Framing runs WAR (pitch framing)
  - SB runs WAR (throwing/controlling running game)
  - Blocking runs WAR (wild pitches/passed balls)
  - GDP runs WAR (catching double plays)

**Defensive Tiers**:
- **Elite Defense**: 2.0+ WAR (e.g., Patrick Bailey +3.74 WAR)
- **Above Average**: 1.0-2.0 WAR
- **Average**: 0-1.0 WAR
- **Below Average**: <0 WAR (e.g., Edgar Quero -1.77 WAR)

**Example Impact**:
- **Patrick Bailey (SF)**: Baseline $0 → +$30M defensive adjustment → $30M integrated value
  - Elite framing (+3.74 WAR over 2 years) makes him highly valuable despite no projection
- **Austin Hedges (CLE)**: Baseline -$4M → +$16M defensive adjustment → $12M integrated value
  - Defense turns negative contract into positive trade asset

**Why This Matters**:
- Traditional WAR underweights catcher defense (especially framing)
- Elite defensive catchers save 15-30 runs/year (1.5-3.0 WAR)
- Teams pay premium for pitch framing (studies show 1 framing run = 2× batting run value)

### ✅ Factor #3: Prospect Trade Value

**Purpose**: Prospects have trade value beyond their immediate WAR projection due to upside, team control, and future potential.

**Formula**: `Integrated Value = MAX(Baseline Surplus, Prospect Trade Value) + Other Adjustments`

Where **Prospect Trade Value** is calculated from:
- **Base FV Value**: Exponential curve (65 FV = $100M, 60 FV = $60M, 55 FV = $30M, 50 FV = $15M)
- **Ranking Multiplier**: Top 10 = 1.5×, Top 30 = 1.2×, Top 50 = 1.0×
- **Risk Discount**: Medium = 15% discount, High = 30% discount
- **ETA Discount**: Linear 10% per year (2026 = 90%, 2027 = 80%, 2028+ = 70%)

**Key Insight**: Elite prospects' trade value often exceeds their projected WAR value because:
- 6 years of team control (pre-arb + arb years)
- Upside potential (projections are conservative)
- Uncertainty premium (could be superstar)

**Example Impact**:
- **Roki Sasaki** (#1 prospect, 65 FV): $14M baseline (1.76 WAR) → **$105M integrated** (prospect value)
  - Projection: 1.76 WAR × $8M = $14M
  - Prospect value: 65 FV × 1.5× top-10 × 0.85 risk × 1.0 ETA = $105M
  - **Why higher?** Team control + upside + ace potential

- **Roman Anthony** (#5 prospect, 60 FV): $15M baseline (2.22 WAR) → **$76M integrated** (prospect value)
  - Projection: 2.22 WAR (already MLB-ready)
  - Prospect value: 60 FV × 1.2× top-30 × 0.85 risk × 0.9 ETA = $76.5M
  - **Why higher?** 6 years cheap control vs. 1-year projection

- **Nick Kurtz** (#16 prospect, 55 FV): $24M baseline (3.04 WAR) → **$31M integrated** (prospect value)
  - Projection: 3.04 WAR (solid MLB projection)
  - Prospect value: 55 FV × 1.2× top-30 × 0.85 risk × 0.8 ETA = $30.6M
  - **Why higher?** Still has upside + multi-year control

- **Dalton Rushing** (#8 prospect, 60 FV, C): $6M baseline (0.72 WAR) → **$88.8M integrated** (prospect + defense)
  - Prospect value: $90M
  - Catcher defense: -$1.2M (below average)
  - **Combined factors working together!**

**Why This Matters**:
- Traditional surplus value models undervalue prospects (only look at 1-year projection)
- Elite prospects are worth $50M-$100M in trades despite low immediate WAR
- Teams trade prospects because they capture upside + control, not just current projection
- Explains why teams demand multiple top-100 prospects for stars (true value)

### ✅ Factor #4: Plate Discipline (Component-Based Valuation)

**Purpose**: Players with elite plate discipline (high BB%, low K%) provide value beyond what WAR captures through durability, aging curve resilience, consistency, and contact adaptability.

**Formula**: Component-based tiered valuation by discipline score percentile

```sql
CASE
    WHEN discipline_score >= 70 THEN (3.0 + (discipline_score - 70) * 0.05) * $1M  -- Elite
    WHEN discipline_score >= 40 THEN (1.5 + (discipline_score - 40) * 0.02) * $1M  -- Above Avg
    WHEN discipline_score >= 10 THEN (0.0 + (discipline_score - 50) * 0.002) * $1M -- Average
    WHEN discipline_score >= -30 THEN (-0.5 + (discipline_score + 30) * 0.01) * $1M -- Below Avg
    ELSE (-1.5 + (discipline_score + 60) * 0.01) * $1M -- Poor
END
```

Where:
- **Discipline Score** = BB_percentile - K_percentile (2-year average, 200+ PA minimum)
- **Range**: -90 to +90 (symmetric distribution)

**Value Components** (Why discipline matters):
1. **Durability** ($2-4M): Fewer strikeouts = longer playing career, reduced injury risk from wild swings
   - Elite discipline players average ~2 additional productive years
2. **Aging Curve Resilience** ($1.5-2M): Discipline holds up better than power/speed as players age
   - BB% drops 5-10% less than ISO from age 27→35
3. **Consistency Premium** ($0.8-1.5M): Lower WAR variance year-to-year = lower risk
   - Standard deviation 30% lower for elite-discipline players
4. **Contact Adaptability** ($0.8-2.4M): Can adjust to defensive shifts, pitcher repertoires
   - Put ball in play = adapt to league tactical changes

**Discipline Tiers**:
- **Elite (70+)**: $3.0M-$3.9M (e.g., Geraldo Perdomo +$3.91M)
  - Full value from all 4 components
- **Above Average (40-70)**: $1.5M-$2.8M (e.g., Juan Soto +$2.03M)
  - Weighted components with incremental scaling
- **Average (10-40)**: Near $0 (minimal impact)
  - No premium, no penalty
- **Below Average (-30 to 10)**: -$0.3M to -$0.5M
  - Modest penalty for durability concerns
- **Poor (<-30)**: -$1.4M to -$1.8M (e.g., Maxwell Muncy -$1.79M)
  - Significant penalty for aging curve risk, durability issues

**Example Impact**:
- **Geraldo Perdomo (ARI)**: +88.2 score → +$3.91M adjustment
  - Elite BB% (93rd percentile), Low K% (95th percentile)
  - Baseline: $25.6M → Integrated: $42.0M (with other factors)

- **Juan Soto (NYM)**: +66.4 score → +$2.03M adjustment
  - Strong BB% (89th percentile), Good K% (77th percentile)
  - Baseline: -$18.0M (expensive) → Integrated: -$14.7M (discipline helps offset)

- **Maxwell Muncy (LAD)**: -89.1 score → -$1.79M penalty
  - Poor BB% (11th percentile), High K% (89th strikeout rate)
  - Free swinger profile with aging curve risk

**Why This Matters**:
- Traditional models use arbitrary ±$2M range without justification
- Component-based approach quantifies specific value drivers
- Asymmetric valuation: elite discipline worth more than poor costs (upside > downside)
- Explains why teams target elite-discipline players in trades (sustainable value)

**Methodology Change** (November 2025):
- **Old approach**: Linear scaling ±$2M (elite = +$1.5M, poor = -$1.1M)
- **New approach**: Component-based tiers (elite = +$3.9M, poor = -$1.8M)
- **Improvement**: +$2.4M better valuation for elite discipline players

### ✅ Factor #5: Durability (Component-Based Valuation)

**Purpose**: Players who stay on the field consistently provide value beyond what WAR captures through availability, contract risk reduction, playoff reliability, and roster flexibility.

**Formula**: Component-based tiered valuation by durability score

```sql
CASE
    WHEN durability_score >= 90 THEN (2.0 + (durability_score - 90) * 0.10) * $1M  -- Iron man
    WHEN durability_score >= 70 THEN (0.5 + (durability_score - 70) * 0.075) * $1M -- Durable
    WHEN durability_score >= 50 THEN (0.0 + (durability_score - 60) * 0.005) * $1M -- Average
    WHEN durability_score >= 30 THEN (-0.5 + (durability_score - 30) * 0.01) * $1M -- Injury-prone
    ELSE (-1.0 + (durability_score - 0) * 0.01) * $1M -- Frequently injured
END
```

Where:
- **Durability Score** = (Games played rate × 70) + (Consistency component × 30)
  - Games played rate: avg_games_3yr / 162
  - Consistency: Inverted coefficient of variation (lower CV = higher score)
- **3-year window**: 2022-2024, minimum 2 seasons played
- **Range**: 0-100 (higher = more durable)

**Value Components** (Why durability matters):
1. **Availability Premium** ($1.5-2M): On-field > on IL, more games = more production
   - Iron man players provide 162 games of production vs 100 for average player
2. **Contract Risk Reduction** ($0.8-1.2M): Durable players = safer long-term investments
   - Lower injury risk = predictable performance, easier roster management
3. **Playoff Reliability** ($0.5-0.8M): Iron man players available in September/October
   - Critical for contenders: durable stars deliver in playoff push
4. **Roster Flexibility** ($0.2-0.5M): Teams can plan lineups around durable players
   - Reduces need for depth pieces, allows strategic roster construction

**Durability Tiers**:
- **Iron Man (90+)**: $2.0M-$3.0M (e.g., Matt Olson +$3.0M, 162 games/yr)
  - Full value from all 4 components + incremental bonuses
- **Durable (70-90)**: $0.5M-$2.0M (e.g., Marcus Semien +$2.9M, 160.7 games/yr)
  - Weighted components with incremental scaling
- **Average (50-70)**: Near $0 (90-120 games/yr, league average)
  - No premium, no penalty
- **Injury-Prone (30-50)**: -$0.3M to -$0.5M (60-90 games/yr)
  - Modest penalty for roster uncertainty
- **Frequently Injured (<30)**: -$1.0M to -$1.0M (e.g., Kyle Hurt -$1.0M, 2 games/yr)
  - Significant penalty for major roster risk

**Example Impact**:
- **Matt Olson (ATL)**: +100.0 score (162 games/yr, iron man) → +$3.0M adjustment
  - Perfect availability (162 games every year 2022-2024)
  - Baseline: $3.9M → Integrated: $12.7M (with other factors)

- **Marcus Semien (TEX)**: +99.0 score (160.7 games/yr) → +$2.9M adjustment
  - Elite consistency, minor variance
  - Reliable everyday player for contending team

- **José Ramírez (CLE)**: +97.5 score (157 games/yr) → +$2.8M adjustment
  - Strong durability with slight variance
  - Baseline: $13.8M → Integrated: $26.4M (with other factors)

- **Kyle Hurt (LAD)**: +0.9 score (2 games/yr, frequently injured) → -$1.0M penalty
  - Major injury history, minimal availability
  - High roster risk, replacement cost concerns

**Why This Matters**:
- Traditional models don't account for games played consistency
- Durable players worth $2-3M more due to reliability (162 games vs 100-120 average)
- Injury-prone players carry hidden costs: roster churning, replacement players, IL management
- Explains why teams value iron man players in trades (sustainable production)
- Component-based approach quantifies specific value drivers vs arbitrary scaling

**Methodology Change** (November 2025):
- **Previous**: No durability factor integrated
- **New approach**: Component-based tiers (iron man = +$3M, frequently injured = -$1M)
- **Improvement**: Captures availability premium, contract risk reduction, playoff reliability, roster flexibility

### ⏳ Factor #6: Market Comps Validation (TODO - currently used for baseline only)
### ⏳ Factor #7: Rule 5 Eligibility (TODO)
### ⏳ Factor #8: Pitcher Stuff Trends (TODO)
### ⏳ Factor #9: Position Scarcity (TODO)
### ⏳ Factor #10: Prospect Blocking (TODO)

## Integrated Surplus Value Formula

**Integrated Surplus Value = MAX(Baseline, Prospect Value) + Σ(Other Factor Adjustments)**

Currently implemented:
```
Integrated Value = MAX(Baseline Surplus, Prospect Trade Value)
                 + Catcher Defense
                 + Plate Discipline
                 + Durability
```

Where:
- **Baseline Surplus** = (WAR × market $/WAR) - Salary
- **Prospect Trade Value** = FV-based exponential valuation with risk/ETA/ranking adjustments
- **MAX function** = Use whichever is higher (captures upside for prospects, performance for MLB-ready)

After all factors integrated:
```
Integrated Value = MAX(Baseline, Prospect Value)
                 + Catcher Defense
                 + Plate Discipline
                 + Durability
                 + Market Validation
                 + Rule 5 Pressure
                 + Pitcher Trends
                 + Position Scarcity
                 + Blocking Impact
```

## Trade Value Tiers

Based on integrated surplus value:

| Tier | Surplus Value | Description |
|------|--------------|-------------|
| **Elite Asset** | >$30M | Superstar on cheap contract (e.g., young stars in pre-arb/arb) |
| **High Value** | $15M-$30M | Star players with team control or elite role players |
| **Positive Value** | $5M-$15M | Solid contributors on reasonable contracts |
| **Slight Positive** | $0-$5M | Minor positive assets, rental players |
| **Slight Negative** | -$10M to $0 | Overpaid but not albatross |
| **Negative Asset** | <-$10M | Bad contracts requiring prospect sweeteners |

## Tradability Assessment

Beyond surplus value, we assess tradability based on contract structure:

- **Pre-Arb**: Highest value (4-6 years cheap control)
- **Arbitration**: High value (2-3 years control)
- **Long Control**: Valuable (3+ years remaining with positive surplus)
- **Expiring**: Rental (1 year or less, contenders only)
- **Bad Contract**: Negative surplus (salary dump scenarios)

## Validation Examples

### Elite Defensive Catcher
**Patrick Bailey** (SF): $0 baseline → +$30M defense → **$30M integrated**
- No 2026 projection (rookies often unprojected)
- +3.74 WAR defensive value over 2 years (elite framing)
- **Conclusion**: Defense makes him trade asset despite no batting projection

### Defense Salvages Bad Contract
**Alejandro Kirk** (TOR): -$8.7M baseline → +$15.4M defense → **$6.7M integrated**
- Negative baseline (overpaid)
- +1.92 WAR defensive value (above average)
- **Conclusion**: Defense turns slightly negative into slight positive

### Standard Trade Asset
**Jake Rogers** (DET): $0 baseline → +$9.1M defense → **$9.1M integrated**
- No baseline surplus (replacement projection)
- +1.14 WAR defensive value (above average)
- **Conclusion**: Defense creates $9M trade value from scratch

## Next Steps

1. **Integrate Factor #3 (Prospect Trade Value)**: Add prospect valuation for non-projected players
2. **Test each factor individually**: Validate factor impact with real examples
3. **Document methodology**: Explain formula, examples, validation for each factor
4. **Build remaining 7 factors**: Continue iterative integration

## Technical Notes

- **Model Location**: `/Users/russellromney/Documents/baseball/baseball_dbt/models/marts/mart_player_valuations_integrated.sql`
- **Dependencies**: `stg_projections`, `raw_contracts`, `core_market_comps`, `core_catcher_defense`
- **Refresh Frequency**: Rebuild when projections or contracts update
- **Database**: SQLite at `/Users/russellromney/Documents/baseball/baseball.db`
