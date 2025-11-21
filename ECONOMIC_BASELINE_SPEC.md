# Economic Baseline - Foundation Layer

## Problem Statement

Can't evaluate ANY trade without knowing:
1. **Current payroll** - What does each team currently owe?
2. **Future commitments** - What's already locked in for 2026, 2027, etc.?
3. **Arbitration projections** - What will pre-arb/arb players cost?
4. **Payroll capacity** - How much can each team actually spend?
5. **Luxury tax implications** - Who's near the threshold?
6. **40-man roster status** - Physical roster constraints

## Data We Need (Missing)

### 1. Player Salaries
**Source**: FanGraphs Roster Resource, Spotrac, Cot's Contracts
**Required Fields**:
```
playerid
team_code
salary_2025 (current)
salary_2026
salary_2027
salary_2028
salary_2029
aav (average annual value for luxury tax)
contract_type ('guaranteed', 'team_option', 'player_option', 'vesting', 'club', 'pre_arb', 'arb_1', 'arb_2', 'arb_3')
years_remaining
option_details (if applicable)
ntc_ntc (no-trade clause / no-trade list)
```

### 2. Team Payroll Summary
**Source**: FanGraphs, Spotrac
**Required Fields**:
```
team_code
season
committed_payroll (guaranteed money)
estimated_arb_costs
projected_total_payroll
luxury_tax_payroll (uses AAV, not annual salary)
luxury_tax_threshold
tax_penalty_tier (0, 1, 2, 3 for repeat offenders)
revenue_estimate (proxy for spending capacity)
```

### 3. 40-Man Roster Status
**Source**: FanGraphs, MLB.com
**Required Fields**:
```
playerid
team_code
on_40_man (yes/no)
minor_league_level (if not on 40-man: AAA, AA, A+, A, etc.)
options_remaining (0, 1, 2, 3)
rule_5_eligible (yes/no)
service_time_years
service_time_days
```

### 4. Arbitration Projection Model
**Build internally** using regression on historical arb cases

**Inputs**:
- Player WAR over past 3 seasons
- Service time
- Position
- Recent comparable arb settlements

**Output**:
- Estimated arb 1 salary
- Estimated arb 2 salary
- Estimated arb 3 salary

## Models to Build

### Core Layer: `core_team_financials`

```sql
-- Team-level financial snapshot and constraints

WITH committed_contracts AS (
    -- Sum of all guaranteed contracts by team/year
    SELECT
        team_code,
        SUM(salary_2026) as committed_2026,
        SUM(salary_2027) as committed_2027,
        SUM(salary_2028) as committed_2028
    FROM player_contracts
    WHERE contract_type IN ('guaranteed', 'club_option', 'vesting_option')
    GROUP BY team_code
),

arb_estimates AS (
    -- Projected arbitration costs
    SELECT
        team_code,
        SUM(estimated_arb_salary_2026) as arb_2026,
        SUM(estimated_arb_salary_2027) as arb_2027
    FROM player_arb_projections
    GROUP BY team_code
),

pre_arb_estimates AS (
    -- Pre-arb players cost league minimum (~$800k in 2026)
    SELECT
        team_code,
        COUNT(*) * 800000 as pre_arb_2026
    FROM roster_status
    WHERE contract_status = 'pre_arb'
    GROUP BY team_code
)

SELECT
    team_code,

    -- 2026 Payroll
    COALESCE(committed_2026, 0) +
    COALESCE(arb_2026, 0) +
    COALESCE(pre_arb_2026, 0) as projected_payroll_2026,

    -- 2027 Commitments
    COALESCE(committed_2027, 0) +
    COALESCE(arb_2027, 0) as projected_payroll_2027,

    -- Luxury Tax Calculation (uses AAV)
    SUM(CASE WHEN contract_type != 'pre_arb' THEN aav ELSE 800000 END) as luxury_tax_payroll,

    -- Capacity estimates
    CASE
        WHEN team_code IN ('NYY', 'NYM', 'LAD', 'BOS', 'CHC', 'SFG') THEN 300000000  -- Big market
        WHEN team_code IN ('TB', 'OAK', 'CLE', 'MIL', 'PIT') THEN 100000000  -- Small market
        ELSE 180000000  -- Medium market
    END as estimated_spending_capacity,

    -- Available space
    estimated_spending_capacity - projected_payroll_2026 as available_2026,

    -- Luxury tax proximity
    241000000 - luxury_tax_payroll as distance_to_tax_threshold  -- 2026 CBT threshold

FROM teams
LEFT JOIN committed_contracts USING (team_code)
LEFT JOIN arb_estimates USING (team_code)
LEFT JOIN pre_arb_estimates USING (team_code)
```

### Core Layer: `core_40man_status`

```sql
-- 40-man roster tracking and constraints

SELECT
    team_code,

    -- Current 40-man count
    COUNT(CASE WHEN on_40_man = 1 THEN 1 END) as current_40man_count,
    40 - COUNT(CASE WHEN on_40_man = 1 THEN 1 END) as available_40man_spots,

    -- Options situation
    COUNT(CASE WHEN on_40_man = 1 AND options_remaining = 0 THEN 1 END) as players_out_of_options,

    -- Rule 5 protection needs
    COUNT(CASE WHEN on_40_man = 0 AND rule_5_eligible = 1 THEN 1 END) as prospects_need_protection,

    -- DFA candidates (out of options, negative value)
    COUNT(CASE WHEN on_40_man = 1 AND options_remaining = 0 AND proj_war < 0.5 THEN 1 END) as dfa_candidates,

    -- Roster crunch score (0-100, higher = more constrained)
    100 - (available_40man_spots * 10) +
    (prospects_need_protection * 5) +
    (players_out_of_options * 3) as roster_crunch_score

FROM roster_status
GROUP BY team_code
```

### Mart Layer: `mart_team_trade_capacity`

```sql
-- Combined financial and roster constraints for trade evaluation

SELECT
    team_code,
    window_status,  -- from mart_team_competitive_windows

    -- Financial capacity
    projected_payroll_2026,
    available_2026,
    distance_to_tax_threshold,

    CASE
        WHEN available_2026 > 50000000 AND distance_to_tax_threshold > 30000000 THEN 'high_capacity'
        WHEN available_2026 > 20000000 THEN 'moderate_capacity'
        WHEN available_2026 > 0 THEN 'limited_capacity'
        ELSE 'no_capacity'
    END as financial_flexibility,

    -- Roster capacity
    available_40man_spots,
    roster_crunch_score,

    CASE
        WHEN available_40man_spots >= 3 AND roster_crunch_score < 30 THEN 'flexible'
        WHEN available_40man_spots >= 1 AND roster_crunch_score < 60 THEN 'tight'
        ELSE 'constrained'
    END as roster_flexibility,

    -- Trade constraints
    CASE
        WHEN financial_flexibility IN ('no_capacity', 'limited_capacity')
         OR roster_flexibility = 'constrained'
        THEN 'salary_dump_only'  -- Can only add players if shedding salary

        WHEN window_status IN ('rebuilding')
        THEN 'must_control'  -- Only add controllable players

        WHEN distance_to_tax_threshold < 5000000 AND window_status = 'win_now'
        THEN 'tax_threshold_aware'  -- Close to tax, need creative solutions

        ELSE 'flexible'
    END as trade_constraint_type

FROM core_team_financials
JOIN core_40man_status USING (team_code)
JOIN mart_team_competitive_windows USING (team_code)
```

## Soft Factors to Layer In

Once economic baseline exists, we can add:

1. **Team spending philosophy**
   - Historical willingness to exceed luxury tax
   - Ownership changes / new regimes
   - Rebuild vs win-now mode

2. **Contract tradeability**
   - NTC/NMC blocking trades
   - Unmovable contracts (bad deals, DFAs needed)
   - Salary dumps requiring prospect sweeteners

3. **Arbitration strategy**
   - Teams that avoid arb (trade before arb-3)
   - Teams that extend early (buy out arb years)

## Implementation Priority

### Phase 1: Get the Data (CRITICAL)
- [ ] Scrape/export FanGraphs Roster Resource salary tables
- [ ] Get Spotrac contract details (NTC/NMC, structure)
- [ ] Pull 40-man roster status from MLB.com or FanGraphs

### Phase 2: Build Foundation Models
- [ ] `core_team_financials` - Payroll projections
- [ ] `core_40man_status` - Roster constraints
- [ ] `mart_team_trade_capacity` - Combined trade capacity view

### Phase 3: Build Arb Projection Model
- [ ] Collect historical arbitration data
- [ ] Build regression model for arb 1/2/3 estimates
- [ ] Apply to all current arb-eligible players

### Phase 4: Transaction Validator
- [ ] Function to check if trade is financially possible
- [ ] Function to check if trade is roster-legal
- [ ] Multi-team trade validator

## Without This, We Can't...

- ❌ Know if team can afford a player
- ❌ Evaluate salary dumps
- ❌ Understand why teams trade good players (40-man crunch)
- ❌ Model realistic offseason scenarios
- ❌ Account for competitive balance tax implications
- ❌ Understand why Rays trade differently than Yankees

## This Unlocks...

- ✅ Realistic trade scenarios
- ✅ "Mariners have $30M to spend, here are FA targets in range"
- ✅ "Must DFA player X to add player Y to 40-man"
- ✅ "Salary dump: take bad contract + good prospect"
- ✅ "Can't exceed tax threshold, need creative structuring"
- ✅ Economic baseline for all other models
