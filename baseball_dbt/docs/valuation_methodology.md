# Baseball Player Trade Valuation Methodology

## Overview

This document describes the comprehensive methodology for valuing baseball players in trade contexts. The framework integrates 17 distinct factors (11 Tier 1 + 6 Tier 2) to produce accurate, market-based trade values that reflect real-world decision-making by MLB front offices.

## Core Philosophy

**Component-Based Valuation**: Rather than arbitrary adjustments, each factor quantifies specific, observable value drivers with explicit dollar amounts grounded in baseball economics.

**Market-Based Pricing**: All valuations are anchored to actual MLB contracts and trade history, not theoretical models.

**Transparency**: Every adjustment is explained with clear reasoning about what components it captures and why they matter for trade value.

---

## Integrated Surplus Value Formula

```
Integrated Value = [MAX(Baseline Surplus Value, Prospect Trade Value) + Σ(Additive Adjustments)] × Control Multiplier × Track Record Multiplier × Consistency Multiplier
```

The formula uses three branches to handle different player types:

1. **MLB players with projections**: `(Baseline + All Adjustments) × Control × Track Record × Consistency`
2. **Prospects without MLB projections**: `(Prospect Value + Applicable Adjustments) × Control × Track Record × Consistency`
3. **Players with both**: `(MAX(Baseline, Prospect Value) + All Adjustments) × Control × Track Record × Consistency`

**Key**:
- **Additive factors** (Factors #1-10, #12, #14, #15, #17): Park, catcher defense, prospect value, performance, discipline, durability, rule5, stuff, scarcity, blocking, baserunning, arm strength, positional flexibility, contact quality
- **Multiplicative factors** (Factors #11, #13, #16): Team control, performance history (track record & consistency), defensive competency (on position scarcity)

---

## Factor #1: Baseline Surplus Value

**Formula**: `(WAR × market $/WAR) - Salary`

### Components Captured
- **Production value**: Projected 2026 WAR from Steamer projections
- **Market pricing**: Position-specific, tier-based $/WAR from comparable contracts
- **Contract economics**: 2026 salary commitments

### Market-Based $/WAR (Factor #6: Market Comps Validation)

Dollar per WAR varies by player tier and position scarcity:

| WAR Tier | WAR Range | Base $/WAR | Notes |
|----------|-----------|------------|-------|
| Superstar | 6.0+ | $10-12M | Premium for elite production |
| Star | 4.0-6.0 | $8-10M | High-value regulars |
| Above Average | 2.0-4.0 | $7-8M | Solid contributors |
| Solid | 1.0-2.0 | $5-7M | Replacement to average |
| Replacement | <1.0 | $3-5M | Minimal value |

**Why this matters**: Simply using average $/WAR (often cited as $8M) misses the non-linear market reality where elite players command premium rates and replacement-level players have minimal value.

### Data Sources
- **WAR projections**: Steamer 2026 projections (hitters and pitchers)
- **Salaries**: Spotrac contract data (2026 commitments)
- **Market comps**: Real contracts filtered by tier, position, and recency

---

## Factor #2: Catcher Defense

**Adjustment Range**: -$3M to +$5M

### Components Captured
- **Framing value**: Pitch framing runs above average
- **Blocking**: Wild pitch/passed ball prevention
- **Throwing**: Caught stealing percentage, pop time
- **Game management**: GDP prevention, pitcher performance

### Formula
```
Adjustment = 2-year average defensive WAR × $8M
```

**Tiered Impact**:
- Elite defense (1.5+ dWAR): +$4-5M
- Above average (0.5-1.5 dWAR): +$2-4M
- Average (±0.5 dWAR): ~$0
- Below average (<-0.5 dWAR): -$1 to -$3M

### Why this matters
- Catcher defense is undervalued in basic WAR-based valuations
- Framing alone can be worth 20+ runs per season ($2M+ value)
- Elite defensive catchers allow teams to carry lighter-hitting backups
- Pitch framing, blocking, and game-calling stabilize pitching staff performance

### Data Sources
- Baseball Prospectus framing metrics (2023-2024)
- FanGraphs defensive WAR components
- StatCast catcher metrics (blocking, throwing)

---

## Factor #3: Prospect Trade Value

**Adjustment Range**: $0 to $100M+

### Components Captured
- **Future value (FV)**: Scouting-based talent projection (20-80 scale)
- **Certainty/Risk**: High risk, medium risk, low risk classifications
- **ETA**: Years until MLB arrival (2025-2028+)
- **MLB ranking**: Prospect consensus rankings (top 100)

### Exponential Valuation Curve

Prospect value is non-linear - elite prospects are exponentially more valuable:

| FV Grade | Player Type | Base Value | Notes |
|----------|-------------|------------|-------|
| 70+ | Generational (Wander, Skenes) | $100M+ | Franchise cornerstones |
| 65 | Elite prospect | $80-100M | Near-certain All-Stars |
| 60 | Premium prospect | $50-70M | High probability above-avg MLB regular |
| 55 | Plus prospect | $25-40M | Good chance solid MLB regular |
| 50 | Average prospect | $10-20M | 50/50 MLB contributor |
| 45 | Fringe prospect | $3-8M | Depth/bench player |
| 40 | Org depth | $1-3M | Minimal trade value |

**Risk Adjustments**:
- High risk: -25% (injury history, complex mechanics, hit tool concerns)
- Medium risk: -10% (some questions but solid foundation)
- Low risk: +5% (polished, safe floor)

**ETA Adjustments**:
- 2025-2026 (immediate help): +10% (scarcity premium for MLB-ready talent)
- 2027: baseline
- 2028+: -15% (uncertainty discount)

### Why this matters
- Trade market treats prospects exponentially, not linearly
- One 60 FV prospect ≠ two 50 FV prospects
- Teams vastly prefer elite certainty over multiple lottery tickets
- MLB trade history confirms exponential curve (Soto, Cease, Giolito trades)

### Data Sources
- FanGraphs prospect rankings (MLB-wide and organizational)
- Baseball Prospectus prospect lists
- MLB Pipeline consensus rankings
- Historical trade comparables

---

## Recent Performance Factor

**Adjustment Range**: -$10M to +$10M

### Components Captured
- **Actual vs. projection delta**: How 2025 performance compares to 2026 projection
- **Small sample adjustment**: 50% weight to account for regression
- **Momentum/form**: Recent production informs buyer confidence

### Formula
```
Adjustment = (2025 actual WAR - 2026 projected WAR) × 0.5 × $8M
```

**Example**: Player projects 3.0 WAR in 2026 but posted 5.0 WAR in 2025
- Delta: +2.0 WAR
- Weighted adjustment: +2.0 × 0.5 × $8M = +$8M

### Why this matters
- Recent outperformance increases trade demand (buy-high pressure)
- Recent underperformance creates buy-low opportunities
- 50% weight balances signal vs. noise (small samples regress)
- Captures "hot hand" bias in trade market psychology

### Data Sources
- FanGraphs 2025 actual stats (minimum 100 PA for hitters)
- Steamer 2026 projections for comparison

---

## Factor #4: Plate Discipline

**Adjustment Range**: -$1.5M to +$3.5M

### Components Captured
- **Durability**: Lower K% correlates with longer careers, fewer slumps
- **Aging curve resilience**: High walk rate players age better (can still produce even when bat speed declines)
- **Consistency**: Elite discipline reduces WAR variance (safer investment)
- **Contact adaptability**: Handles velocity/breaking stuff adjustments better

### Formula

**Discipline Score**: `BB_percentile - K_percentile + 50` (0-100 scale)

**Tiered Adjustments by Percentile**:
- **Elite (70+)**: +$3-3.5M
  - Ultra-elite (90+): +$3.5M bonuses for Soto/Trout-level plate discipline
- **Above average (40-70)**: +$1.5-2.8M (scaled linearly)
- **Average (10-40)**: ~$0 (minimal impact)
- **Below average (-30 to 10)**: ~-$0.5M (durability concerns)
- **Poor (<-30)**: ~-$1.5M (aging curve risk, high slump potential)

### Why this matters
- Plate discipline is a stable skill (less volatile than power/speed)
- High walk rate players maintain value even as athleticism declines
- Teams prefer low-variance production for long-term investments
- Elite discipline (Soto, Judge) is rare and underpriced in naive WAR models

### Data Sources
- FanGraphs 2026 projections (BB%, K%)
- Historical aging curves by discipline profile
- League-wide percentile rankings

---

## Factor #5: Durability

**Adjustment Range**: -$2M to +$3M

### Components Captured
- **Availability premium**: Players on field > injured list
- **Contract risk reduction**: Durable players = safer long-term investments
- **Playoff reliability**: "Iron man" players available for critical September/October games
- **Roster flexibility**: Teams can plan around durable players rather than carrying insurance depth

### Formula

**Durability Score**:
```
(Games Played Rate × 70%) + (Consistency × 30%)
```
- Games played rate: 3-year average games / 162 × 100
- Consistency: 100 - (standard deviation of games played across 3 years)

**Tiered Adjustments**:
- **Iron man (90+ score)**: +$2-3M (140+ games/year, low variance)
- **Durable (70-90)**: +$0.5-2M (120+ games/year, reliable)
- **Average (50-70)**: ~$0 (90-120 games/year, league average)
- **Injury-prone (30-50)**: -$0.5 to -$1M (60-90 games/year, roster uncertainty)
- **Frequently injured (<30)**: -$1 to -$2M (<60 games/year, major roster risk)

### Why this matters
- Injuries are a hidden cost: replacement-level substitutes provide minimal value
- Durability compounds with talent: 150 games of 4 WAR pace (6.2 WAR) vs. 100 games (4.1 WAR)
- Teams pay premium for reliability (Freeman, Goldschmidt contracts)
- Injury history is sticky: frequently injured players rarely recover full durability

### Data Sources
- Games played by season (2022-2024)
- IL stints and missed games tracking
- 3-year rolling averages for consistency

---

## Factor #7: Rule 5 Eligibility

**Adjustment Range**: -$2.5M to +$1.5M

### Components Captured
- **40-man roster opportunity cost**: Must protect prospects or lose them
- **Trade urgency premium**: Sellers desperate for borderline prospects
- **Organizational constraints**: Finite 40-man roster space creates forced decisions

### Tiered Adjustments

**Must Protect Now (High Value, 55+ FV)**:
- **Adjustment**: -$2.5M roster crunch cost
- **Why**: Team MUST add to 40-man roster (sacrificing other assets) or risk losing valuable prospect

**Must Protect (Medium Value, 50+ FV)**:
- **Adjustment**: -$1.5M roster crunch
- **Why**: Protection necessary but not as painful (borderline 40-man caliber)

**Trade Urgency (Borderline 45-55 FV)**:
- **Adjustment**: +$1.5M seller desperation premium
- **Why**: Teams often trade Rule 5 eligible prospects rather than protect them, creating buyer's market

**Not Eligible / Unlikely to Protect**:
- **Adjustment**: $0
- **Why**: No roster pressure, normal market dynamics

### Why this matters
- Rule 5 draft creates artificial market distortions
- Teams must choose: protect prospect (roster crunch) or trade him (urgency discount)
- Buyers exploit organizational constraints to acquire talent below market value
- High-value prospects lose value when protection costs roster flexibility

### Data Sources
- FanGraphs prospect eligibility tracker
- Service time rules (years in organization)
- 40-man roster constraints by team
- Historical Rule 5 protection rates by FV

---

## Factor #8: Pitcher Stuff Trends

**Adjustment Range**: -$4M to +$3M

### Components Captured
- **Injury risk premium/penalty**: Sudden drops signal hidden injury (elbow, shoulder)
- **Aging curve signals**: Gradual decline expected, sharp drops = sell urgency
- **Buy-low opportunities**: Temporary dips with stable peripherals (mechanical fix candidates)

### K/9 as Stuff Proxy

Velocity data unavailable, so K/9 (strikeouts per 9 innings) serves as best proxy:
- Strong correlation: higher velocity → more whiffs → more strikeouts
- Observable signal: sudden K/9 drops indicate stuff decline
- Actionable: declining K/9 = sell signal, rising K/9 = buy signal

### Formula

**3-year K/9 trend** (2022-2024):
- Latest K/9
- Year-over-year changes
- Total change over window

**Tiered Adjustments**:
- **Improving (young, +1.0 K/9)**: +$2-3M upside premium
- **Stable (-0.5 to +0.5 K/9)**: $0 (no adjustment)
- **Gradual decline (-1.5 to -0.5 K/9)**: -$0.5 to -$1M (expected aging)
- **Sharp decline (<-2.5 K/9)**: -$2 to -$4M (injury/collapse risk)

**Risk Flags**:
- **High risk**: 15%+ drop in single year (sudden injury signal)
- **Elevated risk**: Total decline >1.5 K/9 over 3 years
- **Aging risk**: Gradual decline + age 32+ (expected deterioration)

### Why this matters
- K/9 decline often precedes major performance collapse (Verlander 2014, Kershaw 2020)
- Sudden drops indicate hidden injury (elbow inflammation, shoulder issues)
- Gradual decline is normal aging, sharp decline is red flag
- Buying declining pitchers = catching falling knives (high bust risk)

### Data Sources
- FanGraphs K/9 stats (2022-2024)
- Year-over-year K/9 changes
- Age-adjusted expectations
- Injury history correlation

---

## Factor #9: Position Scarcity

**Adjustment Range**: -$1M to +$2M

### Components Captured
- **Market premium for scarce positions**: Catcher, shortstop, center field command premium vs. 1B, DH
- **Positional value economics**: Fewer quality players at position = higher value
- **Supply/demand dynamics**: Elite performance at scarce position worth more than at abundant position

### Scarcity Score Calculation

**Based on 2-year MLB data (2023-2024)**:
- Count elite/star players by position (4+ WAR, 3+ WAR)
- Count replacement-level depth
- Calculate scarcity score (0-100): inverted supply curve (fewer elite players = higher score)

**Composite Score**:
```
Scarcity Score = (60% × Elite Scarcity) + (40% × Replacement Scarcity)
```

### Tiered Adjustments

**Premium Scarcity (70+, typically C/SS/CF)**: +$1-2M
- Elite catchers, shortstops, center fielders rare
- Example: Elite C worth more than elite 1B with same WAR

**Elevated Scarcity (50-70)**: +$0.5-1M
- Above-average scarcity positions (2B, 3B, corners)

**Average Scarcity (30-50)**: -$0.5M to +$0.5M (scaled linearly)
- League-average depth positions

**Abundant Supply (<30, typically 1B/DH)**: -$0.5 to -$1M
- Deep positions with many available replacements
- Example: 1B/DH market flooded with options, lower values

### Why this matters
- Positional scarcity drives real trade premiums (Realmuto, Lindor, Buxton contracts)
- Teams overpay for scarce positions, underpay for abundant ones
- Position flexibility increases value (can access scarce position = premium)
- Market inefficiency: casual models ignore positional supply/demand

### Data Sources
- 2-year fielding data (2023-2024) to determine primary positions
- WAR by position to classify elite/star/replacement tiers
- League-wide positional depth analysis

---

## Factor #10: Prospect Blocking

**Adjustment Range**: -$5M to +$2M

### Components Captured
- **Playing time scarcity**: Blocked prospects have uncertain path to at-bats
- **Development risk**: Without consistent playing time, development suffers
- **Trade desperation**: Teams with logjams discount blocked prospects (seller urgency)
- **Certainty premium**: Top prospects with clear path gain value (no competition)

### Blocking Criteria

**TRUE Blocking** (not just organizational depth):
- MLB-ready (ETA 2025-2026, not distant futures)
- Quality threshold (FV 50+, not quad-A depth)
- Position players primarily (relievers = depth, SPs can block but less urgent)
- Multiple prospects arriving in same window at same position

**NOT Blocking**:
- Relief pitchers (teams value bullpen depth)
- Distant ETAs (2028+ = insurance, not blocking)
- Low FV (<50, quad-A depth pieces shuffle on/off roster)
- Prospects 3+ years away (not competing for same job yet)

### Tiered Adjustments

**Severe Block (2+ prospects ahead, ETA overlap)**:
- **Adjustment**: -$3-5M (seller desperation)
- **Why**: Multiple better prospects arriving same window = one must go, buyer leverage

**Moderate Block (1 prospect ahead, ETA overlap)**:
- **Adjustment**: -$2-3M (competing for same job)
- **Why**: Direct competition for playing time, development uncertainty

**Mild Block (prospects ahead, different ETA windows)**:
- **Adjustment**: -$1-2M (depth chart conflict)
- **Why**: Less urgent but still organizational logjam

**Top Prospect at Position**:
- **Adjustment**: +$1-2M (clear path premium)
- **Why**: No competition = certainty about playing time = higher value
- Premium scales with position depth (beating out more prospects = higher premium)

**No Blocking**:
- **Adjustment**: $0
- **Why**: No organizational constraint

### Why this matters
- Playing time is finite: can't give 3 prospects 600 PA at same position
- Top prospects NEED everyday at-bats to develop (platoons stunt growth)
- 40-man roster pressure: MLB-ready prospects must be protected
- Trade urgency: "One has to go" creates seller's market desperation
- Real examples: Mariners trading Kelenic/Julio (OF logjam), Dodgers trading Ruiz (C blocked by Smith)

### Data Sources
- Prospect rankings with ETA, FV, position (FanGraphs 2025 list)
- Team-level prospect depth charts
- Position-level competition analysis (counting 50+ FV prospects at same position/ETA)

---

## Factor #11: Team Control

**Multiplier Range**: 0.4× to 1.75×

### THE Most Fundamental Trade Value Driver

**CRITICAL**: Unlike all other factors (which are additive adjustments), team control is multiplicative - it scales the entire player valuation. A player with 5 years of control is exponentially more valuable than the same player with 1 year, regardless of production level.

### Components Captured
- **Years of control remaining**: Through arbitration, pre-arbitration, or guaranteed contracts
- **Salary arbitrage**: Pre-arb players cost ~$750K (league minimum) for potential star production
- **Market power**: Teams control player's services, preventing free agency
- **Sustained value**: Long control = multiple years of production, not just one season
- **Tradability**: More control = more buyer interest = higher trade value

### Team Control Calculation

**Years of Control Remaining** (2026 baseline):

**Players Under Contract**:
```
years_control_remaining = end_season - 2026 + 1
```
Example: Contract through 2028 = 3 years control

**Pre-Arbitration Players** (0-3 years service):
```
years_control_remaining = 6.0 - service_time
```
Example: 1.5 years service = 4.5 years control (1.5 years pre-arb + 3 years arb)

**Arbitration-Eligible Players** (3-6 years service):
```
years_control_remaining = 6.0 - service_time
```
Example: 4.2 years service = 1.8 years control (until free agency)

**Free Agents** (6+ years service, no contract):
```
years_control_remaining = 0
```
No team control, player can sign anywhere

### Control Classifications

**Pre-Arbitration** (0-3 years service):
- Highest value tier
- League minimum salary (~$750K)
- Team has complete control for 3+ years
- Example: Bobby Witt Jr. (2024) - superstar production at minimum salary

**Arbitration-Eligible** (3-6 years service):
- Rising salary but still below market value
- Team retains control but costs increasing
- Example: Vladimir Guerrero Jr. - expensive but below free agent market

**Signed Free Agent** (6+ service, under contract):
- Full market salary (or team-friendly discount)
- Control through contract term only
- Minimal surplus unless below-market deal

**Free Agent** (6+ service, no contract):
- No team control
- Zero trade value (can't trade player without contract)

### Control Multiplier Formula

```sql
Base Multiplier (by years remaining):
  6+ years:  1.6×
  5 years:   1.5×
  4 years:   1.3×
  3 years:   1.2×
  2 years:   1.1×
  1 year:    0.7×  (rental discount)
  <1 year:   0.4×  (pure rental, contenders only)

Bonuses:
  + Pre-arb:       +0.1×  (league minimum salary = huge surplus)
  + Team option:   +0.05× (flexibility to extend control)
  - Player option: -0.05× (opt-out risk)

Final Multiplier = Base + Bonuses (rounded to 2 decimals)
```

### Multiplier Tiers Explained

**Long Control (1.5-1.75×)**: 5+ years
- Sustained elite value: buyer gets multiple prime years
- Pre-arb players (1.6-1.75×): superstar production at league minimum = massive surplus
- Example: Julio Rodriguez (8 years via extension) = franchise cornerstone

**Medium Control (1.2-1.3×)**: 3-4 years
- Strong control window for competing teams
- Enough time to build around player
- Example: Spencer Strider (3 arb years) = ace with controllable window

**Moderate Control (1.1×)**: 2 years
- Approaching decision point (extend or trade)
- Still tradeable but ticking clock
- Example: Dylan Cease (2 years) = trade value but urgency building

**Short Control (0.7×)**: 1 year (rental)
- Rental discount: limited buyer pool (contenders only)
- One playoff run, then free agency
- Example: Juan Soto (2024 rental) = Yankees paid premium but lost value vs. long-term deal

**Expiring (0.4×)**: <1 year (pure rental)
- Severe discount: very limited market
- Only desperate contenders interested
- Example: Max Scherzer mid-season trade

### Why Multiplicative (Not Additive)

Team control scales ALL value components proportionally:

**Example: 4 WAR player worth $32M baseline**

**6 years control (1.6× multiplier)**:
```
Integrated Value = $32M × 1.6 = $51.2M
Reasoning: 6 years of 4 WAR production = 24 total WAR sustained value
```

**1 year control (0.7× multiplier)**:
```
Integrated Value = $32M × 0.7 = $22.4M
Reasoning: Only 1 year of value, limited buyer pool (contenders only)
```

**Control as additive would be wrong**: Adding $10M for control doesn't capture exponential difference between 1 year and 6 years of production.

### Competitive Window Context

**IMPORTANT**: The control multipliers in this model represent **general market value**. For specific transactions, apply team-specific competitive window adjustments from `mart_team_competitive_windows`:

**Win-Now Teams** (contending for championship):
- Discount long control (0.7×): Need immediate help, not future years
- Premium on short control (1.3×): Willing to pay for rentals
- Example: Dodgers trading for rental arms

**Rebuilding Teams** (tanking, accumulating assets):
- Premium on long control (1.5×): Building for future, need sustained value
- Discount short control (0.5×): Don't want rentals, no use for 1-year players
- Example: White Sox trading Cease for long-term prospects

**Competing Teams** (playoff-caliber, flexible window):
- Balanced multipliers (near 1.0×): Value both short-term and long-term
- Example: Orioles building sustainable contender

**Transaction modeling** (future work):
```
Transaction Value = Base Value × Control Multiplier × Competitive Window Multiplier
```

This two-step approach separates general market value from team-specific context.

### Why This Matters

**Control > Production** in many cases:
- 3 WAR player with 6 years control > 5 WAR player with 1 year control
- Teams pay exponential premium for sustained production vs. one-year value
- Pre-arb stars are unicorns: elite production at league minimum = massive arbitrage

**Real trade examples**:
- **Luis Robert Jr.** (6+ years control, 3-4 WAR) = $40M+ trade value
- **Juan Soto rental** (1 year, 7+ WAR) = $35M trade value (despite higher WAR)
- Control compounds with production: elite player + long control = franchise cornerstone value

**Market inefficiency**: Casual models undervalue control, treating 1 year and 6 years similarly. Reality: control is THE difference between rentals and dynasty-building trades.

### Data Sources
- Spotrac contract data (end dates, option years, service time)
- Cot's Baseball Contracts (arbitration eligibility)
- MLB service time rules (arbitration/free agency thresholds)
- Historical trade comps validating multipliers (Soto, Cease, Guerrero comparisons)

---

## Factor #12: Baserunning Value (Tier 2)

**Adjustment Range**: -$2M to +$6M

### Components Captured
- **Baserunning runs above average (BsR)**: Stolen bases, extra bases taken, avoiding outs on bases
- **Speed premium**: Elite baserunners add WAR through aggressiveness and intelligence
- **Age adjustment**: Speed declines with age, apply depreciation for older players
- **Consistency**: Blend historical performance (70%) with projected performance (30%)

### Formula

**Blended BsR**:
```
Blended BsR = (0.70 × Historical BsR) + (0.30 × Projected BsR)
```

**Age Adjustment**:
- ≤29 years: 1.0× (no adjustment)
- 30-32 years: 0.90× (10% decline expected)
- 33+ years: 0.75× (25% decline, significant speed loss)

**Dollar Value**:
```
Adjustment = (Blended BsR / 10 runs per WAR) × Age Adjustment × $8M per WAR
```

### Tiered Adjustments

**Elite Baserunner (+5-6 BsR)**:
- **Adjustment**: +$4-6M
- **Examples**: Corbin Carroll, Elly De La Cruz, Bobby Witt Jr.
- **Why**: 0.5-1.0 extra WAR from baserunning alone

**Above Average (+2.5-5 BsR)**:
- **Adjustment**: +$2-4M
- **Examples**: Ronald Acuna Jr., Fernando Tatis Jr.
- **Why**: Meaningful baserunning contribution

**Average (±2.5 BsR)**:
- **Adjustment**: ~$0
- **Why**: League-average baserunning adds no premium

**Below Average (-2.5 to -5 BsR)**:
- **Adjustment**: -$1 to -$2M
- **Why**: Baserunning mistakes cost runs, clog bases

**Poor (<-5 BsR)**:
- **Adjustment**: -$2M+
- **Why**: Severe baserunning liability

### Why this matters
- Elite baserunning is undervalued in basic WAR models
- BsR is a stable skill (more predictable than power surges)
- Speed creates havoc for defenses (distraction value beyond raw stats)
- Age curves are steep: 33+ year olds rarely maintain elite speed
- Examples: 2023 Ronald Acuna Jr. (+8.1 BsR), Billy Hamilton career (+6 BsR avg)

### Data Sources
- FanGraphs baserunning runs (BsR) - 3-year historical average
- Steamer baserunning projections (BsR component)
- Age from most recent season

---

## Factor #13: Performance History / Track Record (Tier 2, Multiplicative)

**Multiplier Range**: 0.80× to 1.10×

### Components Captured
- **Track record reliability**: Established players with sustained performance
- **Sample size confidence**: More seasons of data = higher certainty
- **Consistency multiplier**: Low WAR volatility = stable, predictable production
- **Risk discount**: Rookies/unproven players have higher bust risk

### THE Key Distinction: Multiplicative, Not Additive

Unlike most factors (which add/subtract dollars), performance history **scales the entire valuation** based on reliability:

- **Elite track record (1.10×)**: 4+ seasons, high consistency, proven star
- **Unproven player (0.80×)**: <2 seasons, high variance, developmental uncertainty

**Why multiplicative**: A proven 4 WAR player is worth MORE than an unproven 4 WAR projection - the former has demonstrated consistency, the latter might bust. This reliability premium/discount applies to ALL value components.

### Formula

**Reliability Score** (based on sample size):
```
Reliability Score = MIN(
  (Seasons Played × 20) + (Sample Size / threshold × 30),
  100
)
```
- Hitters threshold: 1500 PA
- Pitchers threshold: 400 IP

**Consistency Score** (based on WAR volatility):
```
Consistency Score = 100 - (WAR Range × consistency_penalty)
```
- Lower WAR variance = higher score
- Ranges from 40 (very volatile) to 100 (rock solid)

### Track Record Tiers

**Elite Track Record (1.10×)**:
- 5+ seasons, 2000+ PA / 600+ IP
- Consistent performance (low WAR variance)
- **Examples**: Mike Trout, Mookie Betts, Gerrit Cole
- **Why**: Proven stars with sustained excellence

**Established (1.05×)**:
- 3-4 seasons, 1200+ PA / 300+ IP
- Moderate consistency
- **Examples**: Julio Rodriguez, Spencer Strider
- **Why**: Track record established, low bust risk

**Developing (1.00×)**:
- 2-3 seasons, 600+ PA / 150+ IP
- **Why**: Baseline - emerging players, average uncertainty

**Limited Sample (0.90×)**:
- 1-2 seasons, <600 PA / <150 IP
- **Why**: Small sample, regression risk

**Unproven (0.80×)**:
- Rookies, <1 season
- **Why**: High bust risk, no MLB track record

### Why this matters
- Established players have lower downside risk (predictable performance)
- Teams pay premium for proven reliability vs. projection uncertainty
- Consistency reduces variance: elite players deliver floor + ceiling
- Real examples:
  - **Ronald Acuna Jr.** (elite track record 1.10×): Proven MVP-caliber star
  - **Jackson Holliday** (unproven 0.80×): Top prospect but no MLB sample

### Data Sources
- Historical WAR by season (FanGraphs, 2018-2024)
- Career PA (hitters) or IP (pitchers)
- WAR volatility calculations

---

## Factor #14: Arm Strength (Tier 2)

**Adjustment Range**: -$1M to +$5M

### Components Captured
- **Throwing arm value**: Arm runs above average for OF, C, SS, 2B, 3B
- **Position multipliers**: Premium for positions where arm matters most
- **Sample confidence**: 3-year averages reduce noise
- **Catcher throwing**: Stolen base prevention (rSB) for catchers specifically

### Formula

**Position-Weighted Arm Value**:
```
Adjusted Arm Value = (Arm Runs × Position Multiplier × Sample Confidence) / 10 runs per WAR × $8M
```

**Position Multipliers**:
- Catcher: 1.1× (elite arm prevents steals, controls running game)
- CF/RF: 1.0× (most valuable OF arm positions)
- Shortstop: 0.9× (important but less range-impacting)
- LF/2B/3B: 0.7-0.8× (valuable but less critical)
- 1B/DH: N/A (arm doesn't matter)

**Sample Confidence**:
- 1000+ innings: 1.0× (high confidence)
- 500-1000 innings: 0.9× (moderate confidence)
- 300-500 innings: 0.8× (lower confidence)
- <300 innings: excluded (insufficient sample)

### Tiered Adjustments

**Elite Arm (+5-10 arm runs)**:
- **Adjustment**: +$3-5M
- **Examples**: Aaron Judge (RF), Adolis García (RF), Sean Murphy (C)
- **Why**: Elite arms prevent 5-10 runs per season (0.5-1.0 WAR)

**Above Average (+2.5-5 arm runs)**:
- **Adjustment**: +$1-3M
- **Why**: Meaningful defensive contribution

**Average (±2.5 arm runs)**:
- **Adjustment**: ~$0
- **Why**: League-average arm, no premium

**Below Average (-2.5 to -5 arm runs)**:
- **Adjustment**: -$0.5 to -$1M
- **Why**: Defensive liability, runners take extra bases

**Poor (<-5 arm runs)**:
- **Adjustment**: -$1M+
- **Why**: Severe defensive weakness

### Why this matters
- Strong arms deter runners (distraction value beyond raw stats)
- Elite OF arms prevent extra bases, get outs on throws
- Catcher arms prevent steals, control running game
- Position matters: elite RF arm worth more than elite LF arm
- Examples: Aaron Judge (+8 arm runs 2023), Sean Murphy elite CS%

### Data Sources
- FanGraphs fielding stats: Arm runs above average (2022-2024)
- StatCast arm strength, throw velocity (when available)
- Catcher rSB (stolen base runs) for catchers specifically

---

## Factor #15: Positional Flexibility (Tier 2)

**Adjustment Range**: $0 to +$3M

### Components Captured
- **Multi-position capability**: Ability to play multiple defensive positions competently
- **Roster construction value**: Flexible players allow teams to carry fewer bench players
- **Platoon optimization**: Flexibility enables better matchup management
- **Injury insurance**: Can fill in at multiple positions when starters are hurt

### Formula

**Flexibility Score** (0-100):
```
Flexibility Score = (
  20 × Number of positions played (max 5)
  + 30 × (Has premium position capability: C, SS, CF)
  + 25 × (Position span score: IF/OF vs. IF-only vs. OF-only)
  + 25 × (Quality score: weighted by innings at each position)
)
```

**Position Groups**:
- **Super-utility (4+ positions)**: Can play both IF and OF, including premium positions
- **Multi-position (3 positions)**: Versatile within position group (IF or OF)
- **Limited flexibility (2 positions)**: Can play 1-2 adjacent positions
- **Single position**: No meaningful flexibility

**Dollar Value**:
```
Adjustment = (Flexibility Score / 100) × Base Premium × Quality Multiplier

Base Premium by position combo:
  - C + other positions: $3M (catchers who can play other spots extremely rare)
  - SS/CF + other premium: $2.5M (premium position flexibility)
  - IF + OF capability: $2M (true utility value)
  - 3+ IF positions: $1.5M (infield utility)
  - 2 positions (adjacent): $0.5-1M (limited flexibility)
```

### Tiered Adjustments

**Elite Flexibility (90+ score)**:
- **Adjustment**: +$2.5-3M
- **Examples**: Utility players who can start at 4+ positions including premium spots
- **Why**: Roster construction multiplier - worth extra roster spot

**Strong Flexibility (70-90 score)**:
- **Adjustment**: +$1.5-2.5M
- **Examples**: Players with 3+ positions, at least one premium
- **Why**: Significant roster value, matchup optimization

**Moderate Flexibility (50-70 score)**:
- **Adjustment**: +$0.75-1.5M
- **Examples**: Corner IF/OF who can play 2-3 spots
- **Why**: Useful roster flexibility

**Limited Flexibility (30-50 score)**:
- **Adjustment**: +$0.25-0.75M
- **Examples**: 1B/DH types with minimal other capability
- **Why**: Minor roster value

**No Flexibility (<30 score)**:
- **Adjustment**: $0
- **Why**: Single-position specialist

### Why this matters
- Roster construction: 26-man roster limits make flexibility premium
- Injury replacement: Teams value "break glass in emergency" options
- Platoon advantage: Can optimize matchups with flexible players
- Bench composition: One versatile player = three specialists
- Real examples:
  - Kiké Hernández (7 positions): Premium utility value
  - Josh Rojas (2B/3B/OF): Strong trade value despite average production
  - Marwin Gonzalez career: Flexibility extended career despite declining production

### Data Sources
- FanGraphs positional data (innings by position, 2022-2024)
- Defensive metrics at each position (qualify for position if 150+ innings)
- Historical positional usage patterns

---

## Factor #16: Defensive Competency (Tier 2, Multiplicative)

**Multiplier Range**: 0.15× to 1.0× (applied to position scarcity adjustment)

### Components Captured
- **Defensive skill level**: Range, hands, positioning, instincts
- **Position scarcity amplification**: Elite defense at premium positions commands huge premium
- **Defensive value asymmetry**: Poor defense severely reduces value at premium positions
- **Market reality**: Teams pay massive premiums for elite defenders at SS, CF, C

### THE Key Distinction: Multiplicative on Position Scarcity, Not Additive

Unlike additive factors, defensive competency **scales position scarcity value** based on defensive skill:

- **Elite defender at SS**: Gets FULL shortstop scarcity premium (1.0× of ~$5M)
- **Average defender at SS**: Gets baseline scarcity value (0.7× of ~$5M)
- **Poor defender at SS**: Gets minimal scarcity value (0.15× of ~$5M)

**Why multiplicative on scarcity (not base value)**: Position scarcity premium exists BECAUSE of defensive requirements. A poor defender at SS doesn't deserve the SS scarcity premium - they're essentially a 2B playing out of position.

### Formula

**Composite Defensive Score** (0-100):
```
Composite Score = (
  40% × UZR/150 percentile (range and positioning)
  + 30% × DRS percentile (defensive runs saved)
  + 20% × OAA percentile (outs above average, StatCast)
  + 10% × Fielding percentage percentile (error rate)
)
```

**Defensive Multiplier** (applied to position scarcity only):
```
Multiplier = CASE
  WHEN percentile >= 80 THEN 1.0    -- Elite: full scarcity premium
  WHEN percentile >= 60 THEN 0.85   -- Above avg: strong scarcity value
  WHEN percentile >= 40 THEN 0.70   -- Average: baseline scarcity value
  WHEN percentile >= 20 THEN 0.40   -- Below avg: reduced scarcity value
  ELSE 0.15                          -- Poor: minimal scarcity value
END
```

**Impact Calculation**:
```
Modified Position Scarcity = Base Position Scarcity × Defensive Multiplier

Example - Elite SS (90th percentile defense):
  Base SS scarcity: +$5M
  Defensive multiplier: 1.0×
  Final scarcity value: $5M × 1.0 = $5M

Example - Poor SS (10th percentile defense):
  Base SS scarcity: +$5M
  Defensive multiplier: 0.15×
  Final scarcity value: $5M × 0.15 = $750K
```

### Tiered Impact

**Elite Defense (80th+ percentile, 1.0× multiplier)**:
- **Impact**: Full position scarcity premium
- **Examples**: Dansby Swanson (SS), Cal Raleigh (C), Byron Buxton (CF)
- **Why**: Elite defenders at premium positions are unicorns - command massive premiums

**Above Average (60-80th percentile, 0.85× multiplier)**:
- **Impact**: Strong scarcity value (85% of maximum)
- **Why**: Good defenders at premium spots still valuable

**Average (40-60th percentile, 0.70× multiplier)**:
- **Impact**: Baseline scarcity value (70% of maximum)
- **Why**: League-average defense = standard scarcity premium

**Below Average (20-40th percentile, 0.40× multiplier)**:
- **Impact**: Reduced scarcity value (40% of maximum)
- **Why**: Defensive liability reduces position value

**Poor (<20th percentile, 0.15× multiplier)**:
- **Impact**: Minimal scarcity value (15% of maximum)
- **Examples**: Poor defenders at premium positions often shift positions
- **Why**: Essentially playing out of position - deserve minimal premium

### Position-Specific Impact

**Premium Positions (C, SS, CF)** - High impact:
- Base scarcity: +$4-6M
- Elite defense: +$4-6M total (1.0×)
- Poor defense: +$600K-900K total (0.15×)
- **Difference**: $3-5M swing based on defensive skill

**Semi-Premium Positions (2B, 3B, corners)** - Moderate impact:
- Base scarcity: +$1-3M
- Elite defense: +$1-3M total (1.0×)
- Poor defense: +$150K-450K total (0.15×)

**Low-Premium Positions (1B, DH)** - Minimal impact:
- Base scarcity: -$0.5M to +$0.5M
- Defensive skill has minimal effect (little scarcity to amplify)

### Why this matters
- **Positional requirements drive scarcity**: SS/CF/C are scarce BECAUSE defense matters
- **Market inefficiency**: Defensive metrics underweight real trade value of elite gloves at premium spots
- **Asymmetric value**: Elite defense at premium position = massive premium, poor defense = position change
- **Real examples**:
  - Dansby Swanson contract (7yr/$177M): Elite SS defense commanded premium
  - Bobby Witt Jr.: Elite SS defense amplifies already elite bat
  - Andrelton Simmons: Defense alone provided $15-20M annual value at peak
  - Trevor Story moved to 2B: Poor SS defense = position change

### Data Sources
- FanGraphs defensive metrics (UZR, DRS, 2022-2024)
- StatCast Outs Above Average (OAA)
- Fielding percentage (error rate baseline)
- Position-specific defensive percentiles

---

## Factor #17: Contact Quality - Talent vs Results Gap (Tier 2)

**Adjustment Range**: -$1.5M to +$1.5M

### Components Captured
- **Talent vs. results asymmetry**: Contact quality metrics (EV, Barrel%, HardHit%) vs. actual production
- **Buy-low opportunities**: Players with elite contact but poor results (BABIP/HR luck)
- **Sell-high flags**: Players with weak contact but strong results (regression candidates)
- **Skill vs. outcome**: Contact quality is more stable/predictive than batting outcomes

### Formula

**Performance-Contact Gap** (percentile difference):
```
Gap = Actual Performance Percentile - Contact Quality Percentile

Performance Metrics:
  - wRC+ (weighted runs created plus)
  - OPS+ (on-base plus slugging plus)
  - Batting runs above average

Contact Quality Metrics:
  - Exit velocity (average and max)
  - Barrel rate (optimal contact: 95+ mph, 10-50° launch angle)
  - Hard-hit rate (95+ mph contact)
  - Expected wOBA (xwOBA) vs actual wOBA
```

**Contact Quality Score** (0-100):
```
Contact Score = (
  35% × Exit Velocity Percentile
  + 35% × Barrel Rate Percentile
  + 20% × Hard-Hit Rate Percentile
  + 10% × Max EV Percentile
)
```

**Dollar Adjustment**:
```
Adjustment = CASE
  -- Buy-low candidates (negative gap = contact > results)
  WHEN gap < -15 THEN +$1,500,000  -- Elite contact, unlucky results
  WHEN gap < -10 THEN +$1,000,000  -- Strong contact, poor results
  WHEN gap < -5  THEN +$500,000    -- Slight underperformance

  -- Neutral (results match contact)
  WHEN gap BETWEEN -5 AND 5 THEN $0

  -- Sell-high candidates (positive gap = results > contact)
  WHEN gap > 15 THEN -$1,500,000   -- Weak contact, lucky results
  WHEN gap > 10 THEN -$1,000,000   -- Poor contact, overperforming
  WHEN gap > 5  THEN -$500,000     -- Slight overperformance
END

Scale: ±$100K per percentile point (capped at ±$1.5M)
```

### Tiered Adjustments

**Elite Buy-Low (gap < -15, contact >> results)**:
- **Adjustment**: +$1.5M
- **Examples**: Dylan Crews (-35.5 gap), Patrick Bailey (-16.6 gap)
- **Why**: Elite contact quality with poor results = BABIP/HR luck, prime breakout candidate
- **Signal**: High barrel rate, strong EV, but low wRC+ = regression to talent likely

**Moderate Buy-Low (gap -15 to -5)**:
- **Adjustment**: +$500K to +$1M
- **Why**: Good contact quality underperforming, value upside

**Neutral (gap -5 to +5)**:
- **Adjustment**: $0
- **Why**: Results match contact quality - fair value

**Moderate Sell-High (gap +5 to +15)**:
- **Adjustment**: -$500K to -$1M
- **Why**: Results ahead of contact quality, regression risk

**Severe Sell-High (gap > +15, results >> contact)**:
- **Adjustment**: -$1.5M
- **Examples**: Geraldo Perdomo (+74.5 gap)
- **Why**: Weak contact with strong results = unsustainably lucky, prime regression candidate
- **Signal**: Low barrel rate, weak EV, but high wRC+ = BABIP/HR luck inflating value

### Contact Quality Tiers

**Elite Contact (90+ score)**:
- Strong exit velocity (>90 mph avg), high barrel rate (>10%)
- Outcome-independent skill - sustainable even with bad BABIP luck
- **Examples**: Aaron Judge, Juan Soto, Yordan Alvarez

**Above Average Contact (70-90 score)**:
- Good EV (87-90 mph), solid barrel rate (6-10%)
- **Examples**: Freddie Freeman, Mookie Betts

**Average Contact (50-70 score)**:
- League-average EV (~87 mph), moderate barrel rate (4-6%)

**Below Average Contact (30-50 score)**:
- Weak EV (84-87 mph), low barrel rate (2-4%)
- Regression risk if currently performing well

**Poor Contact (< 30 score)**:
- Very weak EV (<84 mph), minimal barrel rate (<2%)
- Likely replacement-level performer long-term

### Why this matters
- **Contact quality is more stable than outcomes**: EV/Barrel% correlate year-to-year better than wRC+
- **BABIP/HR luck is real**: Players with strong contact and poor results often break out next year
- **Market inefficiency**: Teams over-value recent results, under-value contact quality
- **Real examples**:
  - **Dylan Crews** (2024): Elite contact (-35.5 gap), poor results → +$1.5M buy-low premium
  - **Geraldo Perdomo** (2024): Weak contact (+74.5 gap), strong results → -$1.5M sell-high discount
  - **Randy Arozarena** (2023→2024): Weak contact, regression to weak results = trade to Mariners
  - **Matt Chapman** (2023→2024): Elite contact, breakout year after poor 2023

### Data Sources
- StatCast contact quality metrics (exit velocity, barrel rate, hard-hit rate, 2024 season)
- FanGraphs offensive metrics (wRC+, wOBA, 2024 season)
- xwOBA vs. wOBA gap (expected outcomes vs. actual outcomes)
- Historical BABIP regression analysis

---

## Integration and Model Architecture

### dbt Model Flow

```
Raw Data → Staging → Core Factors → Integrated Mart
```

1. **Raw tables**: Historical stats, projections, contracts, prospects
2. **Staging models**: Clean, standardized data (stg_prospects_unified, stg_contracts, etc.)
3. **Core factor models**: Individual factor calculations (core_catcher_defense, core_durability, etc.)
4. **Mart model**: `mart_player_valuations_integrated` combines all factors

### Quality Assurance

**Testing**:
- Not-null constraints on critical columns (player_id, player_name, integrated_surplus_value)
- Data validation tests for each factor
- 255 total tests across all models (including 82 tests for Tier 2 factors)

**Validation**:
- Compare to real trade comps (Soto, Cease, Giolito, etc.)
- Sanity checks: elite players should show +$30M+ value, replacement-level near $0
- Factor interactions reviewed for double-counting (e.g., catcher defense not already in baseline WAR)

---

## Usage Notes

### Interpreting Trade Values

**Value Tiers**:
- **Elite Asset (>$30M)**: Franchise cornerstones (Soto, Ohtani, top prospects)
- **High Value ($15-30M)**: All-Star level players or premium prospects
- **Positive Value ($5-15M)**: Solid contributors, above-average talent
- **Slight Positive ($0-5M)**: Depth pieces, fringe MLB players
- **Slight Negative (-$10-0M)**: Replacement-level with unfavorable contracts
- **Negative Asset (<-$10M)**: Bad contracts (overpaid veterans)

### Trade Construction

Teams typically match total value within ~20% margin:
- Elite prospect (60 FV, $60M) ≈ 2-3 solid MLB players ($20M each)
- Star player (5 WAR, $30M value) ≈ 1 premium prospect + depth pieces

### Limitations

**What this model does NOT capture**:
- Team-specific fit/needs (contender vs. rebuilder)
- Luxury tax implications
- Clubhouse chemistry/leadership
- International bonus pool considerations
- Player preferences/no-trade clauses

---

## Version History

**v1.0** (Nov 2024): Baseline + Catcher Defense + Prospect Value + Recent Performance + Plate Discipline + Durability

**v1.1** (Nov 2024): Added Market Comps Validation (Factor #6) - tier-based $/WAR

**v1.2** (Nov 2024): Added Rule 5 Eligibility (Factor #7) - roster constraint economics

**v1.3** (Nov 2024): Added Pitcher Stuff Trends (Factor #8) - K/9 based injury/decline signals

**v1.4** (Nov 2024): Added Position Scarcity (Factor #9) - supply/demand positional adjustments

**v1.5** (Nov 2024): Added Prospect Blocking (Factor #10) - organizational depth chart logjams

**v1.6** (Nov 2024): Added Team Control (Factor #11) - multiplicative control multiplier (0.4× to 1.75×)

**v1.7** (Jan 2025): Added 3 Tier 2 Factors:
- Factor #12: Baserunning Value (additive, -$2M to +$6M)
- Factor #13: Performance History / Track Record (multiplicative, 0.80× to 1.10×)
- Factor #14: Arm Strength (additive, -$1M to +$5M)

Updated formula to include new multiplicative factors (track record & consistency)

**v1.8** (Nov 2025): Added 3 more Tier 2 Factors:
- Factor #15: Positional Flexibility (additive, $0 to +$3M)
- Factor #16: Defensive Competency (multiplicative on position scarcity, 0.15× to 1.0×)
- Factor #17: Contact Quality - Talent vs Results Gap (additive, -$1.5M to +$1.5M)

Key innovations:
- Factor #16 multiplies position scarcity (not base value) - elite defenders at premium positions get full scarcity value
- Factor #17 identifies buy-low (elite contact, poor results) and sell-high (weak contact, strong results) opportunities
- All Tier 2 factors integrated with comprehensive testing and validation

---

## References

- FanGraphs (projections, prospect rankings, historical stats, defensive metrics)
- Baseball Prospectus (framing, advanced metrics)
- StatCast (contact quality metrics: exit velocity, barrel rate, hard-hit rate)
- Spotrac (contract data)
- MLB trade history (validation comps)
- Baseball economics research (Baumer & Zimbalist, "The Sabermetric Revolution")

---

**Model Owner**: Russell Romney
**Last Updated**: November 2025
**Status**: Production (all 17 factors integrated and tested - 11 Tier 1 + 6 Tier 2)
