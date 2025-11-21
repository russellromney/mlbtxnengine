## Phase 1b Implementation Complete: Advanced Valuation Framework

## Overview

We've built a **comprehensive, context-aware player valuation system** that extends your existing framework with 6 new models covering Tier 1 and Tier 2 enhancements, plus competitive window analysis and team-specific valuations.

## What Was Built

### **Tier 1: Must-Build Features** ✅

#### 1. Service Time / Contract Control (`core_roster_status.sql`)

**Purpose**: Calculate contract control timelines and financial value of team control.

**Key Calculations**:
- Contract status (pre-arb, arb-eligible, FA-eligible)
- Years of control remaining (0-6)
- Years to free agency / arbitration
- Arbitration year (arb1, arb2, arb3)
- Super-two potential
- Control premium value ($M)
- Pre-arb surplus value ($M)

**Key Flags**:
- `dfa_risk`: On 40-man, no options, low value
- `has_roster_flexibility`: On 40-man with options
- `rule_5_exposure`: Not on 40-man, low service time, valuable
- `valuable_40man_asset`: Young, optionable, productive

**Example Insight**:
```sql
-- Pre-arb players with elite production = massive surplus value
SELECT player_name, proj_war, pre_arb_surplus_millions
FROM core_roster_status
WHERE contract_status = 'pre_arb'
  AND proj_war >= 3.0
ORDER BY pre_arb_surplus_millions DESC
```

**Value**: Identifies cheap, controllable talent (pre-arb stars) and roster crunch situations (DFA risks).

---

#### 2. Contact Quality Leading Indicators (`core_contact_quality.sql`)

**Purpose**: Use Statcast metrics to identify undervalued (buy-low) and overvalued (sell-high) players.

**Key Metrics**:
- Contact quality score (0-100 composite of EV, barrel%, hard-hit%)
- Contact quality tier (elite → poor)
- Performance-contact gap (results vs. underlying metrics)
- Expected wRC+ based on contact quality

**Key Flags**:
- `is_buy_low_candidate`: Strong contact (90+ EV, 10%+ barrels), weak results (wRC+ < 100)
- `is_sell_high_candidate`: Weak contact (< 88 EV, < 8% barrels), strong results (wRC+ > 115)
- `is_breakout_candidate`: Good contact + young + improving projection
- `is_regression_candidate`: Results significantly better than contact suggests

**Value Estimates**:
- `buy_low_upside_war`: Potential WAR gain if contact quality translates
- `sell_high_risk_war`: Potential WAR loss if regression occurs

**Example Insight**:
```sql
-- Buy-low candidates: target before market adjusts
SELECT player_name, actual_exit_velocity_2024, actual_barrel_pct_2024,
       actual_wrc_plus_2024, buy_low_upside_war
FROM core_contact_quality
WHERE is_buy_low_candidate = 1
  AND age < 28
ORDER BY buy_low_upside_war DESC
```

**Value**: Identify market inefficiencies - players to acquire cheap or sell high before regression.

---

#### 3. 40-Man Roster Optimization (`core_option_years_value.sql`)

**Purpose**: Calculate roster flexibility value from option years remaining.

**Key Calculations**:
- Option status (full_options, good_options, limited_options, no_options)
- Roster flexibility score (0-100)
- Roster flexibility premium ($M based on options × player quality)
- Roster flexibility WAR bonus

**Key Flags**:
- `is_development_asset`: Young (< 26) + options + upside
- `is_roster_management_asset`: Quality player + options (can platoon/rest)
- `is_dfa_candidate`: No options + below replacement + on 40-man
- `is_option_crunch_risk`: Last option year + unproven
- `is_premium_40man_asset`: Young + options + productive (elite trade chip)

**Roster Flexibility Value**:
- 3 options + 2+ WAR player = $6M premium
- 2 options + 2+ WAR player = $4M premium
- 1 option + 2+ WAR player = $2M premium

**Example Insight**:
```sql
-- Premium 40-man assets: ideal trade chips
SELECT player_name, age, option_years_remaining, proj_war,
       roster_flexibility_premium_millions
FROM core_option_years_value
WHERE is_premium_40man_asset = 1
ORDER BY roster_flexibility_premium_millions DESC
```

**Value**: Identifies roster flexibility value and DFA candidates (roster crunch situations).

---

### **Tier 2: High-Value Features** ✅

#### 4. Development Trajectory Flags (`core_player_trajectory.sql`)

**Purpose**: Identify improving vs. declining players, adjust for platoons and injuries.

**Trajectory Analysis**:
- Age phase (development, peak, maintenance, decline)
- Trajectory class (strong_improvement → sharp_decline)
- Development score (0-100, 50 = neutral)
- Age-adjusted trajectory (expected_growth, development_concern, surprising_growth, age_decline)

**Flags**:
- `is_breakout_trajectory`: Young (< 27) + projected +0.5 WAR improvement + 2+ WAR projection
- `is_decline_trajectory`: Old (30+) + projected -1.0 WAR decline

**Example Insight**:
```sql
-- Breakout candidates: buy before they break out
SELECT player_name, age, war_projection_delta, proj_war
FROM core_player_trajectory
WHERE is_breakout_trajectory = 1
  AND age < 25
ORDER BY war_projection_delta DESC
```

---

#### 5. Platoon Adjustments (`core_player_trajectory.sql`)

**Purpose**: Reduce value for platoon-only players.

**Key Calculations**:
- `is_platooned`: Flag for platoon designation
- `platoon_type`: vs_lhp_only, vs_rhp_only, other
- `platoon_playing_time_factor`: 0.55 for platoon players, 1.0 for full-time
- `platoon_adjusted_war`: WAR × platoon factor

**Example**:
- Player projected for 3.0 WAR
- But platooned vs LHP
- Adjusted WAR = 3.0 × 0.55 = **1.65 WAR**

**Value**: Don't overvalue platoon pieces - they get ~half the playing time.

---

#### 6. Injury Risk Adjustments (`core_player_trajectory.sql`)

**Purpose**: Discount players with current injuries or injury risk.

**Injury Severity**:
- Healthy, minor, moderate, severe, unknown
- Injury type flags (Tommy John, shoulder, hamstring, concussion, back)
- Injury risk score (0-100, higher = more risk)

**Injury-Adjusted WAR**:
- Healthy: 1.0× (no discount)
- Minor (day-to-day): 0.95× (5% discount)
- Moderate (10-day IL): 0.85× (15% discount)
- Severe (60-day IL): 0.60× (40% discount)

**Combined Adjustment**:
- `fully_adjusted_war`: proj_war × platoon_factor × injury_factor

**Example Insight**:
```sql
-- High-risk players to avoid
SELECT player_name, injury_severity, injury_risk_score,
       proj_war, fully_adjusted_war
FROM core_player_trajectory
WHERE injury_risk_score > 70
ORDER BY proj_war - fully_adjusted_war DESC  -- Biggest discounts
```

**Value**: Don't overpay for injured or injury-prone players.

---

### **Phase 1b Original Goals** ✅

#### 7. Competitive Window Classification (`mart_team_competitive_windows.sql`)

**Purpose**: Algorithmically classify all 30 teams' competitive windows.

**Algorithm**:
```python
IF avg_core_years_control < 2.5 AND weak_farm:
    window = 'win_now'  # Core expiring soon, no help coming

ELIF avg_core_years_control 2.5-4.5 AND decent_roster:
    window = 'competing'  # Balanced

ELIF strong_prospects arriving soon:
    window = 'opening'  # Building toward contention

ELIF weak_MLB AND strong_farm:
    window = 'rebuilding'  # Maximize future value
```

**Inputs**:
- Core players' years of control
- Prospect system strength and ETA
- Current roster quality and age
- Payroll capacity

**Outputs**:
- `window_status`: win_now, competing, opening, rebuilding
- `window_confidence`: 0-100 confidence score
- `immediate_war_multiplier`: 0.5-1.3× (how much to value current production)
- `prospect_value_multiplier`: 0.5-1.5× (how much to value prospects)
- `control_value_multiplier`: 0.7-1.5× (how much to value years of control)

**Example**:
| Team | Window | Core Control | Prospects | Immediate WAR Mult | Prospect Mult |
|------|--------|--------------|-----------|-------------------|--------------|
| LAD  | win_now | 2.1 years    | 3 elite   | 1.3× (premium)    | 0.5× (discount) |
| BAL  | competing | 4.0 years  | 5 solid   | 1.0× (neutral)    | 0.9× (slight discount) |
| CWS  | rebuilding | 1.5 years | 8 elite   | 0.5× (discount)   | 1.5× (premium) |

**Value**: Different teams value the same player differently based on their timeline.

---

#### 8. Team-Context Valuation Model (`mart_trade_values_team_context.sql`)

**Purpose**: Calculate what each player is worth **to each specific team**.

**The Big Integration**: Combines ALL previous models:

**Universal Value Components** (same for all teams):
```
Enhanced Universal Value =
  Base Surplus (WAR × $8M - Salary)
  + Position Flexibility Bonus
  + Prospect Upside Bonus
  + Roster Flexibility Premium (options)
  + Contract Control Premium
  + Buy-Low Upside Bonus
```

**Team-Specific Multipliers** (varies by team):
```
Team-Specific Value =
  Enhanced Universal Value ×
  Depth Multiplier ×        # Does player address a weakness?
  Window Multiplier ×       # Does player fit team's timeline?
  Risk Multiplier ×         # Platoon + injury + trajectory
  Market Efficiency Mult    # Buy-low or sell-high?
```

**Depth Multiplier**:
- 1.3× if addresses position weakness (starter WAR < 2.0)
- 1.15× if upgrade at weak position
- 1.05× if marginal upgrade
- 0.7× if redundant depth (strong backup already)
- 1.0× neutral

**Window Multiplier**:
- Win-now team + proven vet with control = 1.2×
- Win-now team + unproven pre-arb player = 0.7×
- Rebuilding team + 4+ years control = 1.4×
- Rebuilding team + expiring contract = 0.4×

**Risk Multiplier**:
- Platoon player = 0.55× (reduced playing time)
- Severe injury = 0.6× (major discount)
- Declining trajectory = 0.9×
- Breakout trajectory = 1.1×

**Example: Willy Adames (SS, 4 WAR, $20M salary)**

| Team | Depth | Window | Risk | Combined Mult | Universal Value | Team Value |
|------|-------|--------|------|---------------|----------------|------------|
| SEA (weak SS, win-now) | 1.3× | 1.1× | 1.0× | 1.43× | $12M | **$17.2M** |
| LAD (strong SS, competing) | 0.7× | 1.0× | 1.0× | 0.70× | $12M | **$8.4M** |
| CWS (rebuilding, short control) | 1.0× | 0.4× | 1.0× | 0.40× | $12M | **$4.8M** |

Same player, **4× difference** in value based on team context!

**Output Columns**:
- `target_team`: Team being valued for
- `enhanced_universal_value`: Base value (same for all teams)
- `depth_multiplier, window_multiplier, risk_multiplier`: Context adjustments
- `combined_multiplier`: Product of all multipliers
- `team_specific_surplus_value`: Final team-specific value
- `net_roster_impact_millions`: Value over current starter
- `team_fit_tier`: elite_fit → poor_fit
- `acquisition_priority`: high_priority, medium_priority, low_priority, not_recommended

**Example Query**:
```sql
-- Which shortstops should the Mariners prioritize?
SELECT
    player_name,
    current_team,
    enhanced_universal_value,
    team_specific_surplus_value,
    combined_multiplier,
    acquisition_priority,
    is_position_weakness,
    net_roster_impact_millions
FROM mart_trade_values_team_context
WHERE target_team = 'SEA'
  AND primary_position = 'SS'
  AND acquisition_priority IN ('high_priority', 'medium_priority')
ORDER BY team_specific_surplus_value DESC
LIMIT 10
```

**Value**: Shows exactly which players each team should target and what they're worth to that specific team.

---

## Testing Framework

Created comprehensive dbt tests for all new models:

### **Core Model Tests** (`schema_tier1_tier2.yml`):

**core_roster_status**:
- Contract status values valid
- Years of control 0-6.5 range
- Control tier values valid
- Flags are binary (0/1)
- Premium values non-negative

**core_contact_quality**:
- Contact quality score 0-100
- Quality tier values valid
- Buy-low/sell-high flags binary
- Estimated metrics in reasonable ranges

**core_player_trajectory**:
- Age phase values valid
- Trajectory class values valid
- Development score 0-100
- Platoon factor 0.5-1.0
- Injury severity values valid
- Combined playing time 0.3-1.0

**core_option_years_value**:
- Options remaining 0-3
- Option status values valid
- Flexibility score 0-100
- Premium values reasonable (< $10M)
- Flags are binary
- Logic test: options_exhausted = 1 → option_years = 0

### **Mart Model Tests** (`schema_competitive_windows.yml`):

**mart_team_competitive_windows**:
- Exactly 30 teams (one per MLB team)
- Window status values valid
- Confidence 0-100
- Multipliers in reasonable ranges
- Team ID 1-30

**mart_trade_values_team_context**:
- No player valued for own team
- Multipliers in reasonable ranges
- Fit tier values valid
- Priority values valid
- Combined multiplier = product of components (within tolerance)

**Run Tests**:
```bash
cd baseball_dbt
uv run dbt test --select core_roster_status core_contact_quality core_player_trajectory core_option_years_value mart_team_competitive_windows mart_trade_values_team_context
```

---

## Files Created

```
baseball_dbt/
├── models/
│   ├── core/
│   │   ├── core_roster_status.sql                 # Service time & contract control
│   │   ├── core_contact_quality.sql               # Buy-low/sell-high indicators
│   │   ├── core_player_trajectory.sql             # Trajectory/platoon/injury
│   │   ├── core_option_years_value.sql            # Roster flexibility value
│   │   └── schema_tier1_tier2.yml                 # Tests for core models
│   └── marts/
│       ├── mart_team_competitive_windows.sql      # Window classification
│       ├── mart_trade_values_team_context.sql     # Team-specific valuations
│       └── schema_competitive_windows.yml         # Tests for mart models
└── docs/
    └── PHASE_1B_IMPLEMENTATION.md                 # This document
```

---

## How to Use

### 1. Build the Models

```bash
cd baseball_dbt

# Build all new models
uv run dbt run --select core_roster_status core_contact_quality core_player_trajectory core_option_years_value mart_team_competitive_windows mart_trade_values_team_context

# Run tests
uv run dbt test --select core_roster_status core_contact_quality core_player_trajectory core_option_years_value mart_team_competitive_windows mart_trade_values_team_context
```

### 2. Query Team-Specific Values

```sql
-- Who should the Mariners target?
SELECT
    player_name,
    primary_position,
    team_specific_surplus_value,
    acquisition_priority,
    depth_multiplier,      -- Does address a need?
    window_multiplier,     -- Fits timeline?
    is_buy_low_candidate,
    years_of_control_remaining,
    option_years_remaining
FROM mart_trade_values_team_context
WHERE target_team = 'SEA'
  AND acquisition_priority = 'high_priority'
ORDER BY team_specific_surplus_value DESC
LIMIT 20
```

### 3. Identify Buy-Low Candidates

```sql
-- Players to acquire before market realizes their value
SELECT
    player_name,
    age,
    actual_exit_velocity_2024,
    actual_barrel_pct_2024,
    actual_wrc_plus_2024,
    proj_wrc_plus,
    buy_low_upside_war,
    years_of_control_remaining
FROM core_contact_quality
WHERE is_buy_low_candidate = 1
  AND age < 28
ORDER BY buy_low_upside_war DESC
LIMIT 15
```

### 4. Find Pre-Arb Stars (Elite Trade Chips)

```sql
-- Cheap, controllable, productive = massive surplus value
SELECT
    player_name,
    team_code,
    age,
    proj_war,
    service_time_years,
    years_of_control_remaining,
    pre_arb_surplus_millions,
    option_years_remaining
FROM core_roster_status
WHERE contract_status = 'pre_arb'
  AND proj_war >= 2.5
ORDER BY pre_arb_surplus_millions DESC
LIMIT 20
```

### 5. Analyze Competitive Windows

```sql
-- Which teams are in which windows?
SELECT
    team_code,
    window_status,
    num_core_players,
    avg_core_years_control,
    total_projected_war,
    num_top_prospects,
    immediate_war_multiplier,
    prospect_value_multiplier
FROM mart_team_competitive_windows
ORDER BY
    CASE window_status
        WHEN 'win_now' THEN 1
        WHEN 'competing' THEN 2
        WHEN 'opening' THEN 3
        WHEN 'rebuilding' THEN 4
    END,
    total_projected_war DESC
```

### 6. Find Roster Crunch Situations

```sql
-- Teams with DFA candidates (40-man space needed)
SELECT
    team_code,
    player_name,
    proj_war,
    option_years_remaining,
    service_time_years,
    dfa_risk
FROM core_roster_status
WHERE dfa_risk = 1
ORDER BY team_code, proj_war ASC
```

---

## Impact on Framework

### Before Phase 1b:
```
Player Value = Base Surplus + Flexibility + Prospect Upside
(~$15M for a 3 WAR player)
```

### After Phase 1b:
```
Universal Value = Base Surplus + Flexibility + Prospect Upside +
                  Control Premium + Roster Flexibility + Buy-Low Upside
(~$22M for same player with pre-arb status + options + good contact)

Team-Specific Value = Universal Value × Context Multipliers
(~$29M for Mariners if addresses weakness + fits window)
(~$11M for Dodgers if redundant depth + wrong timeline)
```

**The same player can now be valued at 3× difference** based on team context!

---

## Next Steps

With Phase 1b complete, here are logical next steps:

### **Immediate**:
1. **Fetch the FG roster data** and run the models
2. **Validate results** - do the classifications make sense?
3. **Document findings** - which teams are in which windows?

### **Phase 2 Options**:
1. **Transaction Validation Engine**
   - Build trade matching logic
   - Check roster legality (40-man, Rule 5, etc.)
   - Balance validation (is trade fair?)

2. **Scenario Generator**
   - Generate realistic trade scenarios
   - Multi-player trades
   - Free agent signing simulations

3. **Park Factors & Platoon Splits**
   - Adjust projections for home park
   - Model platoon splits (vs LHP/RHP)
   - Calculate park-adjusted value

4. **Additional Data Sources**
   - Real contract data (with options, buyouts, etc.)
   - Actual platoon split data
   - Historical injury data for risk modeling

What resonates? What should we tackle next?
