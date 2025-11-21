# Tier 1 & 2 Implementation Plan

**Target**: 27/31 factors (87% coverage)
**Current**: 19/31 factors (61% coverage)
**Gap**: 8 models to build

---

## TIER 1: CRITICAL GAPS (4 models)

### 1. Prospect Blocking Analysis (`core_prospect_blocking.sql`)

**Problem**: Can't evaluate trades without knowing if acquiring Player X blocks Prospect Y's path to MLB.

**Example Scenario**:
- Mariners trade for Willy Adames (SS, 4 WAR, $20M)
- But they have Cole Young (Top 50 prospect, SS, ETA 2026)
- Does Adames block Young's development? Does Young need to move to 2B/3B?
- What's the cost of blocking a top prospect's optimal development path?

**What We Need To Calculate**:

1. **Position conflict detection**:
   ```sql
   FOR each team:
       FOR each position:
           MLB depth (from core_depth_charts): Starter, Backup, Depth
           Prospect depth (from stg_prospects_unified): Top prospects with ETA

           IF (prospect ETA overlaps with MLB player's tenure):
               Flag as blocking conflict
   ```

2. **Blocking severity**:
   - **Hard block**: Top 100 prospect, same position, ETA within 1 year, no clear path
   - **Soft block**: Moderate prospect, same position, could shift positions
   - **No conflict**: Different positions OR prospect ETA >> player tenure

3. **Development cost**:
   - If blocked, what's the cost? (delayed development, suboptimal position)
   - Estimate: Elite prospect blocked for 2 years = -$5-10M in lost value
   - Positional shift penalty (SS → 2B) = -0.5 WAR/year

**Data We Have**:
- ✅ `stg_prospects_unified`: FV grades, ETA, position
- ✅ `core_depth_charts`: MLB depth by position/team
- ✅ `core_roster_status`: Years of control for ML

B players

**Data We DON'T Have**:
- ❌ Minor league depth charts (A, AA, AAA levels)
- ❌ Prospect positional flexibility (can SS prospect play 2B/3B?)
- ❌ Historical positional shift success rates

**My Pushback/Questions**:

1. **Is ETA reliable enough?** FanGraphs ETAs are notoriously inaccurate. A "2026 ETA" could be 2025 or 2027. Should we add uncertainty bands?

2. **Minor league depth**: We only have Top 30 prospects per team. What about the org depth guys at AAA who might block a prospect's path even if they're not elite?

3. **Positional flexibility**: How do we model "can this SS play 2B"? Do we need to manually code positional shift feasibility, or can we infer from historical data?

**Proposed Approach**:

**Model**: `core_prospect_blocking`

**Inputs**:
- Prospects: `stg_prospects_unified` (top 30 per team, FV, ETA, position)
- MLB depth: `core_depth_charts` (starter/backup at each position)
- Player control: `core_roster_status` (years remaining for MLB players)

**Logic**:
```sql
WITH mlb_tenure AS (
    -- How long will current MLB player occupy position?
    SELECT team_code, position, player_name, years_of_control_remaining
    FROM core_roster_status
    JOIN core_depth_charts USING (player_id)
    WHERE is_starter = 1 OR is_backup = 1
),

prospect_timeline AS (
    -- When do prospects arrive?
    SELECT team_code, position, player_name, eta, fv, prospect_tier
    FROM stg_prospects_unified
    WHERE fv >= 45  -- Only prospects with meaningful value
),

conflicts AS (
    -- Detect ETA overlaps
    SELECT
        p.team_code,
        p.position,
        p.player_name as prospect_name,
        p.fv,
        p.eta as prospect_eta,
        m.player_name as mlb_blocker,
        m.years_of_control_remaining as blocker_years,

        CASE
            WHEN p.eta <= (2025 + m.years_of_control_remaining)
            THEN 1 ELSE 0
        END as is_blocked,

        CASE
            WHEN p.fv >= 60 AND p.eta <= 2026 THEN 'hard_block'
            WHEN p.fv >= 50 AND p.eta <= 2027 THEN 'soft_block'
            ELSE 'no_conflict'
        END as blocking_severity
    FROM prospect_timeline p
    INNER JOIN mlb_tenure m
        ON p.team_code = m.team_code
        AND p.position = m.position
)

SELECT *,
    -- Blocking cost (lost development value)
    CASE
        WHEN blocking_severity = 'hard_block' THEN fv * 200000  -- $200K per FV point if hard blocked
        WHEN blocking_severity = 'soft_block' THEN fv * 100000  -- $100K per FV point if soft blocked
        ELSE 0
    END as blocking_cost_estimate
FROM conflicts
```

**Questions for you**:
1. Should we try to model minor league blocking (AAA depth guys), or just focus on MLB blocking for now?
2. Do you have access to positional versatility data, or should I just hard-code "SS can play 2B/3B" type rules?
3. What's more valuable: building this now with limited data, or waiting until we can get full org depth charts?

---

### 2. Park Factor Adjustments (`core_park_factors.sql`)

**Problem**: A player's value changes dramatically based on target team's ballpark.

**Example Scenario**:
- Teoscar Hernández (OF, RHH power hitter, lots of fly balls)
- Dodgers (Dodger Stadium = pitcher's park, suppresses HR)
- Red Sox (Fenway = hitter's park, Green Monster boosts LHH doubles/HR)
- Same player, very different outcomes

**What We Need To Calculate**:

1. **Park factor by stat type**:
   ```
   HR Factor = (Home HR + Home HR allowed) / (Road HR + Road HR allowed)
   > 1.0 = hitter's park
   < 1.0 = pitcher's park
   ```

2. **Player batted ball profile**:
   - GB%, FB%, Pull%, Opposite%
   - Exit velocity, launch angle
   - This tells us HOW player hits (fly ball pull hitter vs. contact spray hitter)

3. **Player × Park interaction**:
   - Pull-heavy RHH + short LF porch (Yankee Stadium) = huge boost
   - Fly ball hitter + Coors Field = massive boost
   - Ground ball hitter + any park = minimal impact

4. **Park-adjusted WAR**:
   ```
   Neutral WAR = 3.5 WAR
   Target park factor = 1.10 (hitter's park)
   Player profile = fly ball pull hitter
   Park-adjusted WAR = 3.5 × 1.15 = 4.0 WAR  (15% boost)
   ```

**Data We Have**:
- ✅ `stg_fg_rosters`: Batted ball data (GB%, FB%, pull%, etc.)
- ✅ Contact quality (exit velo, barrel rate)

**Data We DON'T Have**:
- ❌ Park factors by team and stat type (HR, 2B, 3B, runs)
- ❌ Multi-year park factors (need 3-5 years for stability)
- ❌ Handedness-specific park factors (LHH vs RHH)

**My Pushback/Questions**:

1. **Park factors change**: Fences get moved, humidors installed, altitude effects. Do we need year-specific factors or can we use static averages?

2. **Sample size**: We have batted ball data for ~900 MLB players. Is that enough granularity, or do we need more detailed Statcast data?

3. **Handedness matters**: Fenway's Green Monster helps LHH way more than RHH. Do we need LHH vs RHH park splits, or is that over-engineering?

**Proposed Approach**:

**Model**: `core_park_factors`

**Data Source Options**:
1. **FanGraphs Park Factors** (easiest - CSV export from FanGraphs)
2. **Baseball Savant** (more detailed, requires API scraping)
3. **Hard-code** (manually input 30 teams × 5 stat types = 150 values)

**My Recommendation**: Start with FanGraphs park factors (available as CSV), then refine later.

**Logic**:
```sql
-- Step 1: Load park factors (manual CSV or scrape)
CREATE TABLE raw_park_factors (
    team_code TEXT,
    season INT,
    hr_factor REAL,
    doubles_factor REAL,
    runs_factor REAL,
    lhh_hr_factor REAL,  -- if available
    rhh_hr_factor REAL   -- if available
);

-- Step 2: Calculate player × park fit
WITH player_profiles AS (
    SELECT
        player_id,
        player_name,
        team_code as current_team,
        gb_pct,
        fb_pct,
        pull_pct,
        actual_exit_velocity_2024,
        proj_war
    FROM stg_fg_rosters
),

park_fit AS (
    SELECT
        p.player_id,
        p.player_name,
        p.current_team,
        target.team_code as target_team,
        target.hr_factor,

        -- Player type scoring
        CASE
            WHEN p.fb_pct > 40 AND p.pull_pct > 40 THEN 'fly_ball_pull'
            WHEN p.fb_pct > 40 THEN 'fly_ball'
            WHEN p.gb_pct > 50 THEN 'ground_ball'
            ELSE 'balanced'
        END as player_type,

        -- Park adjustment multiplier
        CASE
            -- Fly ball pull hitters benefit most from HR-friendly parks
            WHEN p.fb_pct > 40 AND p.pull_pct > 40
            THEN 1.0 + ((target.hr_factor - 1.0) * 0.15)  -- 15% sensitivity

            -- Fly ball hitters get moderate boost
            WHEN p.fb_pct > 40
            THEN 1.0 + ((target.hr_factor - 1.0) * 0.10)  -- 10% sensitivity

            -- Ground ball hitters barely affected
            WHEN p.gb_pct > 50
            THEN 1.0 + ((target.hr_factor - 1.0) * 0.03)  -- 3% sensitivity

            ELSE 1.0 + ((target.hr_factor - 1.0) * 0.07)  -- 7% default
        END as park_adjustment_multiplier,

        p.proj_war * park_adjustment_multiplier as park_adjusted_war

    FROM player_profiles p
    CROSS JOIN raw_park_factors target
    WHERE target.season = 2024  -- Use most recent
)

SELECT * FROM park_fit
```

**Questions for you**:
1. Can you export FanGraphs park factors CSV, or should I scrape them?
2. Do we care about handedness-specific factors (LHH vs RHH), or is overall park factor good enough for now?
3. Should I model ALL park effects (HR, 2B, 3B, runs) or just focus on HR since that's the biggest value driver?

---

### 3. Roster Rules Engine (`core_roster_rules.sql`)

**Problem**: Can't validate if a trade is legal without understanding 40-man roster mechanics and Rule 5.

**Example Scenario**:
- Team wants to trade for 3 MLB players
- But only has 1 open 40-man spot
- Must DFA 2 players to make room
- If DFA'd players have no options, they're exposed to waivers (could lose them for nothing)
- Rule 5: If prospect not on 40-man by certain date, exposed to draft

**What We Need To Calculate**:

1. **Rule 5 eligibility**:
   ```
   IF player signed at age 18 AND 5+ years in org AND not on 40-man:
       Rule 5 eligible (must protect or lose)

   IF player signed at age 19+ AND 4+ years in org AND not on 40-man:
       Rule 5 eligible
   ```

2. **40-man roster constraints**:
   - Current: 40/40 spots filled
   - Trade acquires: +2 players
   - Must DFA: 2 players
   - Can those players clear waivers?

3. **Option years mechanics**:
   - Players get 3 option years
   - Already tracked in `core_option_years_value`
   - If 0 options: can't send to minors without DFA (waiver exposure)

**Data We Have**:
- ✅ `core_option_years_value`: option_years_remaining (0-3)
- ✅ `core_roster_status`: is_on_40man, service_time_years
- ❌ Signing age, years in organization (need for Rule 5)

**My Pushback/Questions**:

1. **Rule 5 is complex**: Signing age, years in org, prior Rule 5 status. We don't have this data. Should we:
   - Manually input for key prospects?
   - Scrape from somewhere?
   - Simplify to "prospects with < 2 years service time + not on 40-man = Rule 5 risk"?

2. **Waiver wire outcomes**: If you DFA a player, do they get claimed? That depends on salary, talent, team needs. Should we model claim probability or just flag "DFA risk"?

3. **Is this a blocker?** Can we build trade validation without full Rule 5 modeling, or is that critical?

**Proposed Approach**:

**Model**: `core_roster_rules`

**Logic**:
```sql
-- Simplified Rule 5 logic (without full signing age data)
WITH rule_5_proxy AS (
    SELECT
        player_id,
        player_name,
        team_code,
        service_time_years,
        is_on_40man,
        fv,  -- from prospects table if available

        CASE
            WHEN is_on_40man = 0
             AND service_time_years >= 4  -- Proxy: 4+ years likely Rule 5 eligible
             AND fv >= 45  -- Only care about valuable prospects
            THEN 1 ELSE 0
        END as rule_5_exposure_proxy,

        CASE
            WHEN rule_5_exposure_proxy = 1 AND fv >= 55 THEN 'must_protect'
            WHEN rule_5_exposure_proxy = 1 AND fv >= 50 THEN 'should_protect'
            WHEN rule_5_exposure_proxy = 1 THEN 'at_risk'
            ELSE 'safe'
        END as rule_5_priority

    FROM core_roster_status
    LEFT JOIN stg_prospects_unified USING (player_id)  -- Get FV if prospect
),

dfa_risk AS (
    SELECT
        player_id,
        player_name,
        team_code,
        option_years_remaining,
        proj_war,
        is_on_40man,

        CASE
            WHEN option_years_remaining = 0 AND proj_war < 0.5 THEN 'high_dfa_risk'
            WHEN option_years_remaining = 0 AND proj_war < 1.5 THEN 'moderate_dfa_risk'
            WHEN option_years_remaining = 1 AND proj_war < 0.5 THEN 'option_crunch_risk'
            ELSE 'low_risk'
        END as dfa_risk_tier

    FROM core_option_years_value
    WHERE is_on_40man = 1
)

SELECT * FROM rule_5_proxy
UNION ALL
SELECT * FROM dfa_risk
```

**Questions for you**:
1. Do you have access to signing age / years in org data for Rule 5 calculations?
2. Should we build full Rule 5 logic, or is a "proxy" (4+ years + not on 40-man = risk) good enough?
3. Is roster rule validation critical NOW, or can we punt this until we're actually building trade simulation?

**My Opinion**: This feels like it should be part of **trade validation**, not player valuation. We should build it, but maybe it's not P0 for valuation framework?

---

### 4. Team Spending Philosophy (`core_team_spending_philosophy.sql`)

**Problem**: Some teams won't spend even if they have payroll capacity. Need to know team's actual willingness to spend.

**Example Scenario**:
- Tampa Bay Rays: Revenue ~$300M, payroll ~$90M (30% of revenue)
- New York Yankees: Revenue ~$700M, payroll ~$300M (43% of revenue)
- Both can technically "afford" more, but Rays ownership won't spend

**What We Need To Calculate**:

1. **Historical spending patterns**:
   ```
   Past 5 years:
       Avg payroll / estimated revenue = spending percentage
       Max payroll ever = ceiling
       Luxury tax payments (Y/N) = willingness to exceed threshold
   ```

2. **Ownership classification**:
   - **Big spenders**: Dodgers, Yankees, Mets (will pay luxury tax)
   - **Market-rate spenders**: Most teams (spend to ~85% of revenue)
   - **Budget teams**: Rays, A's, Pirates (spend ~40-50% of revenue)

3. **Spending appetite score (0-100)**:
   ```
   IF historically paid luxury tax: 90-100 (aggressive)
   IF payroll near threshold but never exceed: 70-80 (willing)
   IF payroll well below capacity: 40-60 (conservative)
   IF payroll bottom-5 consistently: 0-30 (cheap)
   ```

**Data We Have**:
- ✅ `core_team_financials`: Current payroll, luxury tax distance
- ❌ Historical payroll (past 5 years)
- ❌ Revenue estimates by team
- ❌ Luxury tax payment history

**My Pushback/Questions**:

1. **Is this necessary for valuation?** We already have `available_2026` in `core_team_financials`. Does "willingness to spend" change player VALUE, or just trade FEASIBILITY?

2. **Revenue is private**: Teams don't publish revenue. We'd have to use estimates (Forbes, etc.). How accurate do these need to be?

3. **Ownership changes**: New ownership (e.g., Mets with Steve Cohen) completely changes spending philosophy. How do we handle regime changes?

**Proposed Approach**:

**My Strong Opinion**: This is **trade feasibility**, not **player valuation**.

A player's value doesn't change based on whether the Rays are cheap. The Rays being cheap just means they WON'T trade for expensive players, not that those players are worth less.

**Recommendation**: Build this as `mart_trade_feasibility` (separate from valuation), and combine it with `mart_team_trade_capacity`.

**Model**: `mart_trade_feasibility`

**Logic**:
```sql
WITH spending_history AS (
    -- Would need to manually load historical payroll data
    -- OR scrape from Spotrac/Cot's Contracts
    SELECT team_code,
           AVG(payroll) as avg_payroll_5y,
           MAX(payroll) as peak_payroll,
           SUM(CASE WHEN paid_luxury_tax = 1 THEN 1 ELSE 0 END) as years_paid_tax
    FROM raw_historical_payroll
    WHERE season BETWEEN 2020 AND 2024
    GROUP BY team_code
),

spending_philosophy AS (
    SELECT
        team_code,
        avg_payroll_5y,
        peak_payroll,
        years_paid_tax,

        CASE
            WHEN years_paid_tax >= 3 THEN 'big_spender'
            WHEN avg_payroll_5y > 180000000 THEN 'market_rate'
            WHEN avg_payroll_5y > 100000000 THEN 'conservative'
            ELSE 'budget_team'
        END as spending_tier,

        CASE
            WHEN years_paid_tax >= 3 THEN 95
            WHEN avg_payroll_5y > 200000000 THEN 80
            WHEN avg_payroll_5y > 150000000 THEN 65
            WHEN avg_payroll_5y > 100000000 THEN 50
            ELSE 25
        END as spending_appetite_score

    FROM spending_history
)

SELECT * FROM spending_philosophy
```

**Questions for you**:
1. Do you agree this is feasibility, not valuation? Or do you think it should affect player values?
2. Should I scrape historical payroll data (Spotrac), or would you rather manually input key data points?
3. Is this P0 for you, or can we defer this until we're building actual trade scenarios?

---

## TIER 2: IMPORTANT GAPS (4 models)

### 5. Performance History Weighting (`core_performance_history.sql`)

**Problem**: Projections are educated guesses. Track record matters. Can't rely on projections alone.

**What This Would Model**:
- 3-year weighted MLB performance (50% recent, 30% prior, 20% older)
- Sample size reliability (200 PA vs 2000 PA)
- MiLB → MLB translation (minor league stats converted to MLB equivalency)
- Consistency score (steady performer vs volatile)

**My Questions**:
1. Do we have 2023, 2024, 2025 historical stats already, or need to load them?
2. Is this more valuable than just using projections (which already incorporate historical performance)?
3. What problem does this solve that projections don't?

**My Pushback**: FanGraphs projections (Steamer, ZiPS) already weight historical performance. Are we rebuilding projection systems, or just want to SEE the historical data for validation?

---

### 6. Baserunning Value (`core_baserunning.sql`)

**Problem**: Missing a WAR component (BsR, sprint speed).

**What This Would Model**:
- BsR (base running runs above average)
- Sprint speed (ft/sec)
- Stolen base attempt rate and success rate
- Baserunning WAR component

**My Questions**:
1. Do we have BsR and sprint speed in any existing data?
2. Is this a big value driver, or minor adjustment? (Most players: ±0.5 WAR from baserunning)

**My Opinion**: This is important for completeness but LOW impact. Most players ±0.5 WAR from baserunning. Should be P2, not P0.

---

### 7. Championship Impact (`core_championship_impact.sql`)

**Problem**: Postseason value ≠ regular season value. Some players perform better/worse in playoffs.

**What This Would Model**:
- Historical playoff performance (small sample warning!)
- Clutch performance (leverage situations)
- Championship probability added (WAR in context of playoff race)

**My Pushback**:
1. Playoff samples are TINY (even great playoff performers have < 100 PA)
2. "Clutch" performance is mostly noise, not skill
3. This feels like over-fitting to narrative

**My Opinion**: This is nice-to-have for contenders, but NOT critical for valuation framework. Defer to Tier 3?

---

### 8. Roster Resilience (`core_roster_resilience.sql`)

**Problem**: Need to model injury replacement scenarios - what happens if your starter gets hurt?

**What This Would Model**:
- Injury replacement depth quality
- Monte Carlo injury simulations (if Starter X injured, Backup Y replaces, what's WAR impact?)
- Floor vs ceiling WAR projections (10th/50th/90th percentile outcomes)

**My Questions**:
1. Is this about TEAM roster resilience, or PLAYER injury risk?
2. Don't we already model injury risk in `core_player_trajectory`?
3. Is this a valuation input or a roster construction output?

**My Pushback**: Feels like this belongs in **roster simulation** (Tier 3+), not valuation framework (Tier 1-2).

---

## My Recommendations - Priority Order

**Build NOW (Tier 1)**:
1. ✅ **Park factors** - High impact, feasible with available data
2. ✅ **Prospect blocking** - Critical for trade evaluation, can build with current data
3. ⚠️ **Roster rules** - Important but maybe defer to trade validation phase?
4. ❌ **Team spending** - This is feasibility, not valuation. Separate model.

**Build NEXT (Tier 2)**:
1. ⚠️ **Baserunning** - Low impact but easy to add if data exists
2. ❌ **Performance history** - Projections already do this. Skip unless you want visibility into historical data.
3. ❌ **Championship impact** - Too subjective, small samples. Defer to Tier 3.
4. ❌ **Roster resilience** - Belongs in roster simulation, not valuation.

**My Proposed Scope**:
- **Build**: Park factors, prospect blocking
- **Defer**: Roster rules (until trade validation), team spending (feasibility not valuation)
- **Skip for now**: Performance history, championship impact, roster resilience (lower ROI)

This gets us to **21/31 factors (68% coverage)** with 2 high-impact models.

---

## Questions for You

1. **Do you agree** that "team spending philosophy" is trade **feasibility** (can this team afford X?) vs player **valuation** (what is X worth?)?

2. **Should I build full Rule 5 logic** now, or defer until we're actually validating trades?

3. **Performance history**: Do you want this for visibility/validation, or do you think projections are missing something?

4. **Championship impact**: Is this important to you, or do you agree it's mostly narrative/noise?

5. **Park factors**: Can you export FanGraphs park factors CSV, or should I scrape/hard-code them?

6. **Prospect blocking**: Should I try to model minor league blocking, or just MLB blocking for now?

Let me know what you think - push back on anything that doesn't make sense.
