# Framework Coverage Tracker

**Last Updated**: 2025-11-19
**Coverage**: 19/47 factors (40%)

This document tracks implementation status of all 47 valuation factors from `thinking.md` + additional factors identified in design sessions. Use this as the single source of truth for "what's built vs what's missing."

**Sources**:
- `thinking.md` (31 original factors)
- Claude chat design session (16 additional factors)

---

## ✅ IMPLEMENTED (19/31)

### Core Player Attributes (10/17)

| Factor | Status | Model(s) | Notes |
|--------|--------|----------|-------|
| **Immediate projection** | ✅ | `stg_fg_rosters` | 2026 WAR, wRC+, ERA projections |
| **Positional flexibility** | ✅ | `core_positional_flexibility_v4`, `core_positional_flexibility_dollars` | Multi-position value with 15% WAR bonus cap |
| **Salary now and future** | ✅ | `core_roster_status`, `stg_contracts` | Salary, AAV, years remaining |
| **Contact quality** | ✅ | `core_contact_quality` | Exit velo, barrel%, hard-hit%, buy-low/sell-high flags |
| **Defensive value** | ✅ | `core_defensive_competency` | OAA, DRS, UZR composite with percentile tiers |
| **Age** | ✅ | `stg_fg_rosters` | Player age from roster data |
| **Development trajectory** | ✅ | `core_player_trajectory` | Age phase, trajectory class, breakout/decline flags |
| **Option years remaining** | ✅ | `core_option_years_value` | 0-3 options, roster flexibility premium |
| **Platoon splits** | ✅ | `core_player_trajectory` | Platoon designation, 0.55× playing time adjustment |
| **Injury history** | ✅ | `core_player_trajectory` | Injury severity (healthy → severe), 0.6-1.0× adjustment |

### Team Context (3/7)

| Factor | Status | Model(s) | Notes |
|--------|--------|----------|-------|
| **Competitive window** | ✅ | `mart_team_competitive_windows` | win_now, competing, opening, rebuilding + multipliers |
| **Organizational depth at position** | ✅ | `core_depth_charts` | Starter/backup WAR, depth quality scores, weakness flags |
| **Team-specific value** | ✅ | `mart_trade_values_team_context` | Depth × window × risk multipliers |

### Advanced Valuation (6/7)

| Factor | Status | Model(s) | Notes |
|--------|--------|----------|-------|
| **Upside based on scouting** | ✅ | `core_prospect_history` | FV grades, prospect upside score with time decay |
| **Prospect history** | ✅ | `core_prospect_history`, `analysis_prospect_outcomes_v2` | Historical rankings, Bayesian outcome analysis |
| **Surplus value** | ✅ | `mart_trade_values_enhanced_v2` | Base: WAR × $8M - salary |
| **Floor vs ceiling** | ✅ | `core_contact_quality` | Buy-low (strong contact, weak results) vs sell-high |
| **Contract control premium** | ✅ | `core_roster_status` | Pre-arb surplus value, years to FA |
| **Roster flexibility** | ✅ | `core_option_years_value` | DFA risk, 40-man asset flags, flexibility premium |

---

## 🔴 TIER 1 - CRITICAL GAPS (10/47)

These are blocking realistic trade evaluation. Must build.

| Factor | Priority | Rationale | Data Needed |
|--------|----------|-----------|-------------|
| **Park factors** | P0 | Player value changes 10-20% by ballpark (Coors vs Oracle Park) | FanGraphs park factors CSV, player batted ball profile |
| **Prospect blocking** | P0 | Can't evaluate if acquiring Player X blocks Prospect Y's development | Minor league depth charts, prospect ETAs by position |
| **Trade cost (prospect capital)** | P0 | "What do I give up?" is as important as "what do I get?" | Prospect ranking → dollar value conversion, trade history |
| **Pitch framing (catchers)** | P0 | Elite framers worth 2-3 WAR, completely missing from current framework | FanGraphs framing runs (Def column) |
| **Plate discipline** | P1 | Chase rate, zone contact%, walk rate trends signal approach quality | FanGraphs plate discipline stats (O-Swing%, Z-Contact%, BB%) |
| **Durability/games played** | P1 | Separate from injury risk - some players play through minor issues | Games played consistency over 3 years |
| **Comparable market pricing** | P1 | What are similar players getting paid/traded for? | Recent FA contracts, trade values for similar profiles |
| **Roster rules (Rule 5, 40-man)** | P1 | Can't validate if trade is legal without understanding roster mechanics | Rule 5 eligibility rules, 40-man constraints |
| **Pitcher velocity trends** | P1 | Fastball ticking up = breakout, ticking down = decline/injury | Year-over-year velo changes from Statcast |
| **Position scarcity in market** | P2 | Run on starting pitching this year? Affects trade leverage | Current FA/trade market analysis by position |

---

## 🟡 TIER 2 - IMPORTANT GAPS (8/47)

High value, should build soon.

| Factor | Priority | Rationale | Data Needed |
|--------|----------|-----------|-------------|
| **Baserunning value** | P2 | Missing WAR component (BsR, sprint speed, SB value) | FanGraphs BsR, Statcast sprint speed |
| **Performance history weighting** | P2 | Track record matters for reliability scoring | 3-year MLB performance, recency weighting |
| **Arm strength/throwing accuracy** | P2 | Separate from defensive metrics, affects OF/IF value | Statcast arm strength, accuracy metrics |
| **Postseason experience** | P2 | Track record in high-leverage October baseball | Playoff performance history (small sample warning) |
| **Service time manipulation risk** | P2 | Keeping prospects down causes friction, affects call-up timing | Service time rules, Super Two thresholds |
| **Waivers eligibility** | P3 | Can you easily move players on/off roster without losing them? | Options remaining + waiver rules |
| **Catcher game-calling** | P3 | Pitcher management value (qualitative but real) | Manual scouting input, pitcher performance with/without catcher |
| **MiLB competition level** | P3 | Age relative to level, league difficulty context | Minor league stats with level/age context |

---

## 🟢 TIER 3 - NICE TO HAVE (10/47)

Lower priority, build if time permits.

| Factor | Priority | Rationale | Data Needed |
|--------|----------|-----------|-------------|
| **Signability** | P3 | Extension probability, FA retention likelihood | Historical extension patterns by agent/player type |
| **Salary dump scenarios** | P3 | Multi-player package deal valuation | Package deal logic, cash considerations |
| **Clubhouse culture** | P3 | Leadership, mentorship, chemistry (qualitative) | Manual input / scouting reports |
| **Championship probability impact** | P3 | Championship leverage beyond regular season WAR | Playoff leverage, championship WPA models |
| **Roster resilience** | P3 | Injury replacement scenarios, Monte Carlo sim | Depth quality, injury replacement WAR |
| **Team spending philosophy** | P3 | Some teams won't spend even with capacity (trade feasibility) | Historical spending patterns, ownership philosophy |
| **Pitch mix depth (pitchers)** | P3 | Can they develop a 3rd pitch? Arsenal projection | Pitch usage, development history |
| **Platoon team balance** | P3 | Does team need more LHH/RHH for balance? | Current roster L/R splits by position |
| **League context (AL/NL)** | P4 | Universal DH makes this less relevant now | Team league, DH usage |
| **Fanbase adulation** | P4 | Marketing/ticket sales (non-baseball ops) | Social media, regional connection |

---

## ⚪ TIER 4 - OUT OF SCOPE

Not planning to implement (non-baseball ops or unrealistic data requirements).

| Factor | Status | Rationale |
|--------|--------|-----------|
| **Fanbase adulation** | ❌ | Marketing/ticket sales, not baseball ops |

---

## Coverage by Category

| Category | Implemented | Tier 1 | Tier 2 | Tier 3 | Total | % Complete |
|----------|-------------|--------|--------|--------|-------|------------|
| **Core Player Attributes** | 10 | 6 | 4 | 3 | 23 | 43% |
| **Performance Context** | 0 | 2 | 2 | 1 | 5 | 0% |
| **Team Context** | 3 | 0 | 1 | 2 | 6 | 50% |
| **Roster Mechanics** | 3 | 1 | 2 | 0 | 6 | 50% |
| **Market Dynamics** | 0 | 2 | 0 | 0 | 2 | 0% |
| **Advanced Valuation** | 3 | 0 | 0 | 4 | 7 | 43% |
| **TOTAL** | **19** | **10** | **8** | **10** | **47** | **40%** |

---

## Next Implementation Target

**Goal**: Reach 70% coverage (33/47 factors) by implementing all Tier 1 gaps.

**Tier 1 Focus** (10 new factors):
1. Park factors
2. Prospect blocking
3. Trade cost (prospect capital)
4. Pitch framing (catchers)
5. Plate discipline
6. Durability/games played
7. Comparable market pricing
8. Roster rules (Rule 5)
9. Pitcher velocity trends
10. Position scarcity

**Result**: 19 + 10 = 29/47 (62% coverage) after Tier 1

**Tier 2 adds**: 8 more factors → 37/47 (79% coverage)

---

## Update Log

| Date | Change | New Coverage |
|------|--------|--------------|
| 2025-11-19 | Initial coverage tracking document created | 19/31 (61%) |
