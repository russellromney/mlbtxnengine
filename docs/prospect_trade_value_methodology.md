# Prospect Trade Value Methodology

**Created**: 2025-11-20
**Model**: `core_prospect_trade_value`
**Purpose**: Convert prospect rankings into dollar values for trade evaluation

---

## Problem Statement

When evaluating trades, we need to answer: **"What does it cost to acquire Player X?"**

This requires translating prospect rankings (FV grades, MLB rankings) into dollar values that can be:
1. Compared against MLB player surplus value
2. Aggregated across multi-prospect packages
3. Adjusted for team context (win-now vs rebuilding)

---

## Design Decisions

### 1. FV → Dollar Value Curve: **EXPONENTIAL**

**Options considered**:
- **Linear**: 60 FV = $60M, 55 FV = $45M, 50 FV = $30M
- **Exponential**: 65 FV = $100M, 60 FV = $60M, 55 FV = $30M, 50 FV = $15M, 45 FV = $5M
- **WAR-based**: Project minor league → MLB WAR, multiply by $/WAR

**Decision**: **Exponential curve**

**Reasoning**:
- **Talent is right-tail distributed**: The top 10 prospects are MUCH more valuable than #50-100 prospects
- **Real trade market reflects this**: Teams don't give up top-5 prospects easily
- **Simplicity**: WAR-based approach requires complex minor league → MLB projection model

**Curve**:
```
65 FV → $100M (generational talent)
60 FV → $60M  (elite prospect)
55 FV → $30M  (very good prospect)
50 FV → $15M  (solid prospect)
45 FV → $5M   (fringe prospect)
<45 FV → $2M  (org depth)
```

---

### 2. Primary Metric: **MLB RANKING TIERS**

**Options considered**:
- **FV grade only**: Ignore MLB ranking
- **Ranking only**: Top 10 = tier 1, 11-30 = tier 2, etc.
- **Hybrid**: FV grade × ranking tier multiplier

**Decision**: **Hybrid (Option B) - FV grade × ranking tier multiplier**

**Reasoning**:
- **Talent concentration at the top**: Top 10 prospects are in a different class
- **Ranking reflects consensus**: MLB ranking incorporates multiple scout opinions
- **Right-tail distribution**: Being #5 vs #50 is a massive difference, even with similar FV

**Ranking tier multipliers**:
```
Top 10:    1.5×  (worth 50% more than FV alone)
Top 30:    1.2×  (worth 20% more)
Top 50:    1.0×  (neutral baseline)
51-100:    0.8×  (discounted)
Fringe:    0.5×  (heavily discounted)
```

**Example**:
- Prospect A: FV 60, #5 overall → $60M × 1.5 = $90M base
- Prospect B: FV 60, #45 overall → $60M × 1.0 = $60M base

---

### 3. Risk Adjustment: **15%/30% DISCOUNT**

**Options considered**:
- **No adjustment**: FV already incorporates risk
- **Risk multiplier**: Low = 1.0×, Med = 0.85×, High = 0.7×

**Decision**: **Risk multiplier (Option B)**

**Reasoning**:
- **Even within same FV, certainty matters**: Low-risk prospects (near MLB-ready, proven) worth more
- **Real GMs behave this way**: Safe prospects command higher prices in trades
- **Risk is separate from talent**: A high-risk 60 FV is less valuable than a low-risk 60 FV

**Multipliers**:
```
Low risk:  1.0×  (no discount - safe bet)
Med risk:  0.85× (15% discount)
High risk: 0.7×  (30% discount)
```

---

### 4. ETA (Time to MLB) Discount: **LINEAR 10% PER YEAR**

**Options considered**:
- **No discount**: Value is value regardless of timing
- **Linear**: 10% discount per year away from MLB
- **Exponential**: 15% → 30% → 50% for each year

**Decision**: **Linear 10% per year (Option B)**

**Reasoning**:
- **Uncertainty increases with time**: Prospects 3+ years away have more development risk
- **Time value of assets**: Teams prefer production sooner (win-now pressure)
- **Not exponential**: GMs discount distant prospects, but not catastrophically

**Multipliers**:
```
2025 ETA (MLB-ready):  1.0×  (no discount)
2026 ETA (1 year):     0.9×  (10% discount)
2027 ETA (2 years):    0.8×  (20% discount)
2028+ ETA (3+ years):  0.7×  (30% discount)
```

---

### 5. Team Context Multiplier: **0.5× TO 1.5× RANGE**

**Options considered**:
- **No team context**: Prospect value is absolute
- **Window-based**: Win-now = 0.5×, Contending = 0.75×, Opening = 1.0×, Rebuilding = 1.5×

**Decision**: **Window-based multiplier (Option B)**

**Reasoning**:
- **Real trade behavior varies dramatically by team**: Rays (rebuilding) value prospects WAY more than Dodgers (win-now)
- **Win-now teams need MLB production NOW**: Prospects 2-3 years away are worthless to contenders
- **Rebuilding teams have time**: Can afford to wait for development

**Multipliers**:
```
Win-now:     0.5×  (prospects worth half - need MLB talent NOW)
Contending:  0.75× (slight discount)
Opening:     1.0×  (neutral baseline)
Rebuilding:  1.5×  (prospects worth 50% more - have time to develop)
```

---

## Formula

```
Base Value = FV_curve(fv_grade) × ranking_tier_multiplier

Adjusted Value (Neutral) = Base Value × risk_multiplier × eta_multiplier

Adjusted Value (Team-Specific) = Base Value × risk_multiplier × eta_multiplier × team_window_multiplier
```

---

## Examples

### Example 1: Elite Top-10 Prospect (Konnor Griffin)
- **FV**: 65, **Rank**: #1, **Risk**: High, **ETA**: 2028, **Team**: PIT (rebuilding)
- Base: $100M (FV 65) × 1.5 (top 10) = **$150M**
- Risk: $150M × 0.7 (high risk) = $105M
- ETA: $105M × 0.7 (2028) = **$73.5M neutral**
- Team: $73.5M × 1.5 (rebuilding) = **$110.25M for PIT**

**Interpretation**: Top prospect in baseball, but high risk and 3+ years away. Worth $73M in neutral context, but Pittsburgh (rebuilding) values him at $110M.

### Example 2: Safe Near-MLB Prospect (Kristian Campbell)
- **FV**: 60, **Rank**: #7, **Risk**: High, **ETA**: 2025, **Team**: BOS (contending)
- Base: $60M (FV 60) × 1.5 (top 10) = **$90M**
- Risk: $90M × 0.7 (high risk) = $63M
- ETA: $63M × 1.0 (2025) = **$63M neutral**
- Team: $63M × 0.75 (contending) = **$47.25M for BOS**

**Interpretation**: MLB-ready elite prospect. Worth $63M neutrally, but Boston (contending, not quite win-now) values slightly lower at $47M.

### Example 3: Mid-Tier Prospect (Colt Emerson)
- **FV**: 55, **Rank**: #8, **Risk**: Med, **ETA**: 2027, **Team**: SEA (contending)
- Base: $30M (FV 55) × 1.5 (top 10) = **$45M**
- Risk: $45M × 0.85 (med risk) = $38.25M
- ETA: $38.25M × 0.8 (2027) = **$30.6M neutral**
- Team: $30.6M × 0.75 (contending) = **$22.95M for SEA**

**Interpretation**: Strong prospect 2 years away. Worth $30.6M neutrally, but Seattle (contending) values at $23M due to timeline mismatch.

---

## Usage in Trade Evaluation

### Single Prospect Trade
Compare prospect trade value to MLB player surplus value:
```
Player X surplus value: $40M
Prospect Y trade value: $30M
→ Fair trade requires additional $10M prospect or MLB asset
```

### Multi-Prospect Package
Aggregate prospect values:
```
Prospect A: $50M
Prospect B: $20M
Prospect C: $10M
Total package: $80M
→ Can acquire MLB player worth up to $80M surplus value
```

### Team Context Matters
```
Dodgers (win-now) trading for prospects:
- Neutral value: $50M
- Dodgers value: $50M × 0.5 = $25M

Orioles (rebuilding) receiving prospects:
- Neutral value: $50M
- Orioles value: $50M × 1.5 = $75M

→ Both sides value same prospect differently (trade inefficiency opportunity)
```

---

## Future Enhancements

1. **Historical trade comps**: Calibrate FV → $$ curve against real trades
2. **Position scarcity**: Premium for SS/CF prospects vs 1B/DH prospects
3. **Organizational fit**: Prospect type × team development system
4. **Package discounts**: 3 × $20M prospects ≠ 1 × $60M prospect (diminishing returns)
5. **WAR-based projection**: Replace FV curve with minor league → MLB WAR model

---

## Data Sources

- **FV grades**: FanGraphs prospect rankings (scouting-based future value grades)
- **MLB rankings**: FanGraphs/MLB.com consensus top 100 lists
- **Risk tiers**: FanGraphs risk classifications (Low/Med/High)
- **ETA**: Projected year of MLB readiness
- **Team windows**: `mart_team_competitive_windows` (win-now, contending, opening, rebuilding)

---

## Validation

To validate model accuracy, compare against real trades:
1. **Castillo trade (2022)**: SEA gave up Noelvi Marte (#11 prospect, FV 60), Edwin Arroyo (#30, FV 55+), Levi Stoudt (FV 45)
   - Model estimate: $90M + $38M + $5M = ~$133M prospect capital
   - Castillo surplus value: ~$120M (4 years × $30M value - $40M salary)
   - **Assessment**: Model overvalued prospects slightly OR Reds accepted below market

2. **Soto trade (2022)**: SD gave up MacKenzie Gore, James Wood, C.J. Abrams, Robert Hassell, Jarlin Susana
   - Model would estimate: ~$200M+ prospect capital (4-5 top-100 prospects)
   - Soto surplus value: ~$250M+ (generational talent, team control)
   - **Assessment**: Reasonable match

---

## Changelog

- **2025-11-20**: Initial methodology documented
  - Exponential FV → $$ curve
  - Ranking tier multipliers (1.5×/1.2×/1.0×/0.8×/0.5×)
  - Risk discount (15%/30% for Med/High)
  - Linear ETA discount (10% per year)
  - Team window multipliers (0.5× to 1.5×)
