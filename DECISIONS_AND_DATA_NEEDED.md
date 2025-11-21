# What I Need From You

**Created**: 2025-11-19
**Status**: Awaiting user input

This document tracks decisions I need you to make and data I need you to provide before proceeding with Tier 1/2 implementation.

---

## CRITICAL DECISIONS (Need answers to proceed)

### 1. Scope Question: What's the goal?

**Context**: We went from 31 factors (61% coverage) to 47 factors (40% coverage) after adding chat insights.

**Question**: What's the target coverage that makes this "good enough" to use?
- Option A: Build all Tier 1 (10 factors) → 62% coverage
- Option B: Build Tier 1 + Tier 2 (18 factors) → 79% coverage
- Option C: Cherry-pick highest ROI factors from Tier 1/2 → ~65% coverage

**My recommendation**: Option C - Build the 6 highest-impact factors:
1. Park factors (huge impact, easy to add)
2. Pitch framing (catchers only, but 2-3 WAR impact)
3. Plate discipline (signals approach quality)
4. Trade cost/prospect capital (can't evaluate trades without this)
5. Prospect blocking (critical for trade logic)
6. Durability (separate from injury risk)

This gets us to 25/47 (53% coverage) with highest ROI.

**Your call**: What coverage % do you need to feel comfortable using this for actual scenario planning?

---

### 2. Valuation vs Feasibility: Where's the boundary?

**Context**: Some "factors" affect player VALUE, others affect trade FEASIBILITY.

**Examples**:
- **Value**: Park factors (player worth more/less based on destination ballpark)
- **Feasibility**: Team spending philosophy (Rays won't spend, but that doesn't change player's value)

**Question**: Should I keep these separate?
- **mart_trade_values_*****: Pure valuation (what is X worth?)
- **mart_trade_feasibility**: Can this trade actually happen? (roster rules, spending, etc.)

**My strong opinion**: YES - separate them. Mix

ing value and feasibility makes the framework messy.

**Your call**: Agree/disagree?

---

### 3. Trade Cost Model: How deep?

**Context**: "What do I give up to get Player X?" is critical but complex.

**Options**:
- **Simple**: Prospect ranking → dollar value (e.g., Top 10 prospect = $50M value)
- **Moderate**: Prospect tier + team context (win-now team discounts prospects)
- **Complex**: Historical trade comp engine (what did similar trades cost?)

**My recommendation**: Start simple (prospect ranking → $$ conversion), refine later.

**Your call**: Is simple good enough, or do you need comp-based pricing?

---

## DATA I NEED YOU TO PROVIDE

### High Priority (Tier 1 blockers)

| Data | Why | Format | Where to Get |
|------|-----|--------|--------------|
| **Park factors** | Player value changes 10-20% by park | CSV with team_code, hr_factor, doubles_factor, runs_factor | FanGraphs park factors page (can you export CSV?) |
| **Framing runs** | Catchers only, but 2-3 WAR impact | Already in FanGraphs? Check Def column | FanGraphs roster data (might already have it) |
| **Plate discipline** | O-Swing%, Z-Contact%, BB%, K% | CSV or add to existing FG roster pull | FanGraphs (likely in current roster data) |

### Medium Priority (Tier 2 nice-to-haves)

| Data | Why | Format | Where to Get |
|------|-----|--------|--------------|
| **Baserunning (BsR)** | Missing WAR component | FanGraphs BsR column | FanGraphs (add to roster pull) |
| **Sprint speed** | Part of baserunning value | Statcast sprint speed (ft/sec) | Baseball Savant |
| **Arm strength** | OF/IF throwing value | Statcast arm strength | Baseball Savant |
| **Pitcher velocity** | Year-over-year FB velo changes | Season avg fastball velo (2023, 2024, 2025) | FanGraphs or Statcast |

### Low Priority (Can defer)

| Data | Why | Format | Where to Get |
|------|-----|--------|--------------|
| **Historical payroll** | Team spending philosophy | 5 years of team payroll | Spotrac / Cot's Contracts |
| **Playoff performance** | Postseason track record | Playoff stats by player | Baseball Reference |
| **MiLB stats** | Minor league context | Level, age, stats | FanGraphs minor league leaderboards |

---

## QUESTIONS I NEED ANSWERED

### Park Factors

1. **Can you export FanGraphs park factors as CSV?**
   - If yes: Send me CSV
   - If no: I'll hard-code 30 teams × 3 factors (HR, 2B, runs) = 90 values manually

2. **Do you care about handedness-specific factors?** (LHH vs RHH at Fenway)
   - If yes: Need LHH/RHH park splits
   - If no: Use overall park factors

**My recommendation**: Overall factors for now, LHH/RHH later if needed.

---

### Prospect Blocking

1. **Do you have minor league depth chart data?** (AAA, AA, A+)
   - If yes: Where is it?
   - If no: Should I just model MLB blocking for now?

2. **Positional versatility**: Can I hard-code "SS can play 2B/3B" rules, or do you have data on actual positional shifts?

**My recommendation**: Model MLB blocking only (top 30 prospects + MLB depth charts). Defer full org charts to later.

---

### Pitch Framing

1. **Is framing data already in your FG roster data?**
   - Check `stg_fg_rosters` for "framing_runs" or similar column
   - If not: I'll add it to the next FG roster pull

**Action**: Let me check what's in `stg_fg_rosters` right now.

---

### Plate Discipline

1. **Do you want full plate discipline breakdown?**
   - O-Swing% (chase rate outside zone)
   - Z-Contact% (contact rate inside zone)
   - BB% (walk rate)
   - K% (strikeout rate)
   - SwStr% (swinging strike rate)

2. **Or just a composite "discipline score"?**

**My recommendation**: Full breakdown (5 metrics), then create composite score.

---

### Trade Cost / Prospect Capital

1. **How should I value prospects?**
   - Option A: FV grade → dollar value (60 FV = $60M, 50 FV = $30M, etc.)
   - Option B: Historical trade comps (what did FV 60 prospects get traded for?)
   - Option C: Surplus value model (project future WAR, discount to present)

2. **Should prospect value vary by team?**
   - Win-now team: Prospects worth LESS (they need MLB production NOW)
   - Rebuilding team: Prospects worth MORE (they have time to develop)

**My recommendation**:
- Start with FV → $$ conversion (simple)
- Apply team context multiplier (win-now = 0.5×, rebuilding = 1.5×)
- Refine with comps later

---

## MY PROPOSED NEXT STEPS

Based on what I know now, here's what I'd build:

### Phase 1: Highest ROI (This Session)
1. **Park factors** - Need CSV from you or I hard-code
2. **Pitch framing** - Check if data exists, add if not
3. **Plate discipline** - Add O-Swing%, Z-Contact%, BB%, K% to FG roster pull

**Deliverable**: 3 new models, 22/47 factors (47% coverage)

### Phase 2: Trade Logic (Next Session)
4. **Trade cost model** - Prospect FV → dollar value with team context
5. **Prospect blocking** - ETA conflicts with MLB depth

**Deliverable**: 2 new models, 24/47 factors (51% coverage)

### Phase 3: Fill Remaining Tier 1 (Future)
6. **Durability** - Games played consistency
7. **Pitcher velocity trends** - Year-over-year FB changes
8. **Comparable market pricing** - FA/trade comps by player type

**Deliverable**: 3 more models, 27/47 factors (57% coverage)

---

## WHAT I NEED FROM YOU RIGHT NOW

1. **Decision**: What coverage % is "good enough"? (Option A/B/C above)
2. **Decision**: Agree to separate valuation vs feasibility models?
3. **Data**: Can you export FanGraphs park factors CSV?
4. **Data**: Check if framing/discipline stats are in current `stg_fg_rosters`
5. **Decision**: Simple prospect valuation (FV → $$) or comp-based?

Let me know and I'll start building.
