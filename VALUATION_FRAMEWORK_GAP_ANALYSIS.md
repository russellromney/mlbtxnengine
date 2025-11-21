# Player Valuation Framework - Gap Analysis

Based on thinking.md requirements. Mapping all 30+ valuation factors to current implementation status.

## ✅ IMPLEMENTED (What we built)

### Core Player Attributes
1. **Immediate projection** - `stg_fg_rosters` (proj_war, proj_wrc_plus)
2. **Positional flexibility** - `core_positional_flexibility_v4`, `core_positional_flexibility_dollars`
3. **Salary now and future** - `core_roster_status` (salary, years_of_control)
4. **Contact quality** - `core_contact_quality` (exit velocity, barrel rate, hard-hit %)
5. **Defensive value** - `core_defensive_competency` (defensive metrics, positional adjustments)
6. **Age** - `stg_fg_rosters`
7. **Development trajectory** - `core_player_trajectory` (age phase, trajectory class)
8. **Option years remaining** - `core_option_years_value`
9. **Platoon splits** - `core_player_trajectory` (platoon status, playing time factor)
10. **Injury history** - `core_player_trajectory` (injury risk score, severity)
11. **Prospect upside** - `stg_prospects_unified` (FV grades, ETA)
12. **Prospect history** - `core_prospect_history`
13. **Surplus value** - `mart_trade_values_enhanced_v2` (WAR × $8M - salary)

### Team Context
14. **Competitive window** - `mart_team_competitive_windows` (win_now, competing, opening, rebuilding)
15. **Organizational depth at position** - `core_depth_charts` (starter/backup WAR, depth quality)
16. **Team-specific value** - `mart_trade_values_team_context` (depth multiplier, window multiplier)

### Advanced Valuation
17. **Floor vs ceiling** - `core_contact_quality` (buy-low/sell-high candidates)
18. **Contract control premium** - `core_roster_status` (pre-arb surplus value)
19. **Roster flexibility** - `core_option_years_value` (DFA risk, 40-man asset value)

## 🔴 MISSING (Need to build)

### Critical Gaps

#### 1. **Current contribution to winning World Series**
- **What**: Postseason value, clutch performance, championship probability impact
- **Why missing**: Current models focus on regular season WAR only
- **Build**: `core_championship_impact`
  - Playoff performance history
  - Championship probability added (leverage index)
  - Roster construction for October (bullpen depth, rotation depth)

#### 2. **Blocking/development implications**
- **What**: Does acquiring player X block prospect Y's development path?
- **Why missing**: No minor league depth or ETA conflict analysis
- **Build**: `core_prospect_blocking`
  - Minor league depth at each position by level (AAA, AA, A+)
  - ETA overlap detection
  - Development path conflicts
  - Playing time allocation model

#### 3. **Roster depth (raise floor, not lower ceiling)**
- **What**: How does adding player improve worst-case scenarios vs best-case?
- **Why missing**: Current depth charts show starter/backup, not injury replacement scenarios
- **Build**: `core_roster_resilience`
  - Injury replacement scenarios (simulation)
  - Depth quality score by position
  - Floor vs ceiling WAR projections (10th/50th/90th percentile)

#### 4. **Park factors**
- **What**: How will this player perform at target team's home park?
- **Why missing**: No park adjustment in current projections
- **Build**: `core_park_adjustments`
  - Ballpark factors by stat (HR, 2B, 3B, etc.)
  - Player type × park interaction (pull hitter to short porch)
  - Neutral → park-adjusted WAR

#### 5. **Base running value**
- **What**: Speed, baserunning instincts, stolen bases
- **Why missing**: Not in current projection tables
- **Build**: `core_baserunning`
  - BsR (base running runs above average)
  - Sprint speed
  - Stolen base attempt rate and success rate
  - Baserunning WAR component

#### 6. **Previous statistical performance (weighted MLB >> MiLB)**
- **What**: Track record in majors vs minors, recency weighting
- **Why missing**: Only current year projections, no historical context
- **Build**: `core_performance_history`
  - 3-year MLB performance (weighted: 50% recent, 30% prior, 20% older)
  - Minor league translation to MLB equivalency
  - Reliability score based on sample size

#### 7. **Rule 5 status**
- **What**: Is player eligible for Rule 5 draft? Must they stay on 40-man?
- **Why missing**: No roster rules engine
- **Build**: `core_roster_rules`
  - Rule 5 eligibility
  - 40-man roster requirements
  - Minor league options remaining (detailed)
  - Service time manipulation considerations

#### 8. **Salary dump scenarios**
- **What**: Would bad contract be acceptable if prospect X included?
- **Why missing**: No package deal valuation logic
- **Build**: `core_package_valuation`
  - Multi-player trade value calculations
  - Salary dump thresholds (how much salary = 1 prospect tier)
  - Cash considerations modeling

#### 9. **Signability**
- **What**: Will player sign extension? Free agent retention probability?
- **Why missing**: No player preference or market modeling
- **Build**: `core_signability`
  - Extension probability (based on age, performance, team market)
  - Free agent fit scores (market size, contention, money)
  - Historical extension patterns by agent/player type

#### 10. **Clubhouse culture**
- **What**: Leadership, mentorship, chemistry
- **Why missing**: Qualitative factor, no data source
- **Build**: `core_intangibles` (manual input)
  - Leadership score (subjective)
  - Mentorship value for young players
  - Team chemistry fit

#### 11. **Fanbase adulation**
- **What**: Marketing value, ticket sales, jersey sales
- **Why missing**: Not baseball operations metric
- **Build**: `core_fan_value` (optional, low priority)
  - Social media following
  - Regional connection (local player)
  - Star power / name recognition

#### 12. **Club salary habits/abilities**
- **What**: Mets can spend more than Rays
- **Why missing**: Team payroll context exists but not spending philosophy
- **Build**: `core_team_finances`
  - Historical spending patterns by team
  - Ownership willingness to pay luxury tax
  - Market size / revenue estimates
  - Spending flexibility score

### Data Gaps

#### 13. **Statcast metrics not in depth charts**
- Need to source: exit velo, barrel rate, hard-hit % for ALL players
- Currently only have for players with 100+ batted ball events
- **Fix**: Join Statcast data from Baseball Savant API

#### 14. **Detailed contract structure**
- Need: NTC/NMC clauses, deferred money, performance bonuses
- Currently have: basic salary, years remaining
- **Fix**: Scrape Spotrac or FanGraphs contract details

#### 15. **Minor league rosters and stats**
- Need: Full org depth charts (AAA → rookie ball)
- Currently have: Top 30 prospects only
- **Fix**: FanGraphs org depth charts or MiLB API

#### 16. **Free agent contract predictions**
- Need: Market value estimates for every FA
- Currently have: None
- **Fix**: MLB Trade Rumors predictions or build regression model

## 🟡 PARTIALLY IMPLEMENTED (Needs enhancement)

### 1. **Positional flexibility** (have framework, need refinement)
- **Current**: Multi-position eligibility, defensive competency
- **Missing**: Context-dependent value (flexibility matters more for win-now teams)
- **Enhancement**: Add scarcity adjustments, positional value curves

### 2. **Organizational depth** (have position depth, missing org-wide)
- **Current**: MLB starter/backup at each position
- **Missing**: Minor league depth, injury replacement depth
- **Enhancement**: Full organizational depth chart (40-man + prospects)

### 3. **Surplus value** (have calculation, missing context)
- **Current**: Simple WAR × $8M - salary
- **Missing**: Positional scarcity, team context adjustments
- **Enhancement**: Already in `mart_trade_values_team_context` but could add more factors

## 🎯 PRIORITY RANKING FOR NEW MODELS

### Tier 1 - Critical for Trade Evaluation
1. **core_prospect_blocking** - Can't evaluate trades without knowing who gets blocked
2. **core_park_adjustments** - Major impact on player value by destination
3. **core_roster_rules** - Must understand 40-man roster mechanics
4. **core_team_finances** - Need realistic spending constraints

### Tier 2 - Important for Realistic Valuation
5. **core_performance_history** - Track record matters for risk assessment
6. **core_baserunning** - Missing WAR component
7. **core_championship_impact** - Different value for contenders
8. **core_roster_resilience** - Depth matters for injury scenarios

### Tier 3 - Nice to Have
9. **core_signability** - Affects long-term value
10. **core_package_valuation** - Multi-player trade logic
11. **core_intangibles** - Subjective but real

### Tier 4 - Optional
12. **core_fan_value** - Non-baseball operations

## 📋 NEXT STEPS

### Immediate (This Session)
1. Create `core_park_adjustments.sql` - Park factors by team and player type
2. Create `core_prospect_blocking.sql` - ETA conflicts and development path analysis
3. Create `core_roster_rules.sql` - Rule 5, 40-man, options tracking

### Short-term (Next Session)
4. Create `core_championship_impact.sql` - Postseason value metrics
5. Create `core_performance_history.sql` - Historical performance weighted model
6. Create `core_baserunning.sql` - Base running value component

### Medium-term
7. Enhance `mart_trade_values_team_context` with new factors
8. Build trade package evaluator (multi-player deals)
9. Create transaction validator (roster rules + salary + value)

### Long-term
10. Build free agent market model
11. Add extension probability modeling
12. Create full transaction simulation engine

---

## Summary Stats

**Total Factors in thinking.md**: 31
**Currently Modeled**: 19 (61%)
**Missing**: 12 (39%)
**Partially Implemented**: 3

**Critical Gaps**: 4 models needed immediately
**Important Gaps**: 4 models needed soon
**Nice to Have**: 4 models eventually
