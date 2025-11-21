## Depth Chart Modeling Methodology

## Overview

This document explains how we model team depth charts to assess organizational depth, identify positional needs, and calculate team-specific player valuations.

## Data Source

Depth chart data comes from the **FanGraphs RosterResource API**, which provides:
- Depth chart role (1 = starter, 2 = backup, 3+ = depth)
- Player positions
- Roster mechanics (40-man, options, service time)
- Performance projections and actuals

See [fangraphs_roster_api.md](../data_sources/fangraphs_roster_api.md) for details.

## Core Concepts

### 1. Depth Chart Role

FanGraphs assigns each player a `role` value indicating their depth chart position:

| Role | Designation | Expected Playing Time |
|------|-------------|----------------------|
| 1    | Starter     | 100% (600+ PA, 180+ IP) |
| 2    | Backup      | ~60% (350-400 PA, 100-120 IP) |
| 3    | Depth #1    | ~30% (150-200 PA, 50-70 IP) |
| 4+   | Depth #2+   | ~15% (spot duty, injuries only) |

### 2. Playing Time Multiplier

We calculate **adjusted WAR** based on expected playing time:

```sql
projected_war_adjusted = proj_war * playing_time_multiplier

WHERE playing_time_multiplier =
  CASE depth_chart_role
    WHEN 1 THEN 1.0    -- Full time
    WHEN 2 THEN 0.6    -- Part time
    WHEN 3 THEN 0.3    -- Spot duty
    ELSE 0.15          -- Emergency only
  END
```

**Example**:
- Player projected for 4.0 WAR
- Depth chart role = 2 (backup)
- Adjusted WAR = 4.0 × 0.6 = **2.4 WAR**

This reflects realistic expected contribution given playing time constraints.

### 3. Organizational Depth Score

For each team/position combination, we calculate a **depth quality score**:

```sql
depth_quality_score =
  SUM(
    proj_war *
    CASE role
      WHEN 1 THEN 1.0   -- Full weight for starter
      WHEN 2 THEN 0.5   -- Half weight for backup
      WHEN 3 THEN 0.25  -- Quarter weight for depth
      ELSE 0.1          -- Minimal weight for deep depth
    END
  )
```

This weighted sum tells us how strong a team's depth is at each position.

**Interpretation**:
- **Score > 6.0**: Elite depth (strong starter + good backup)
- **Score 4.0-6.0**: Solid depth (competent starter + backup)
- **Score 2.0-4.0**: Thin depth (weak starter or no backup)
- **Score < 2.0**: Major weakness

### 4. Position Weakness Identification

A position is flagged as a **weakness** if:

```sql
is_position_weakness =
  CASE
    WHEN starter_war < 2.0 THEN 1  -- Replacement-level starter
    ELSE 0
  END
```

**Teams should prioritize upgrades at positions flagged as weaknesses.**

### 5. Strong Depth Identification

A position is flagged as having **strong depth** if:

```sql
has_strong_depth =
  CASE
    WHEN total_players >= 3           -- 3+ players
     AND backup_war >= 1.0            -- Competent backup
    THEN 1
    ELSE 0
  END
```

**Teams with strong depth can afford to trade from that position.**

## Displacement Analysis

### Who Gets Displaced?

When evaluating adding a new player, we track:

```sql
would_displace_player = LAG(player_name)
  OVER (PARTITION BY team, position ORDER BY depth_rank)

would_displace_war = LAG(proj_war)
  OVER (PARTITION BY team, position ORDER BY depth_rank)
```

This identifies which current player would lose playing time (or be removed from the roster).

### Opportunity Cost Calculation

The **net value** of adding a player is:

```
Net Value = New Player Adjusted WAR - Displaced Player Adjusted WAR
```

**Example**: Adding a 3 WAR SS

| Scenario | Current SS | Displaced Player | Net Value |
|----------|------------|------------------|-----------|
| Team A   | 5 WAR (starter) | No one (blocks better player) | **Negative** |
| Team B   | 1 WAR (starter) | 1 WAR player demoted | **+2 WAR** |
| Team C   | 4 WAR (starter) | 4 WAR player traded | **-1 WAR** (unless trade returns value) |

**Key insight**: The same player has different value to different teams based on their current depth chart.

## Integration with Valuation Framework

### Base Framework (Existing)

```
Adjusted Surplus Value =
  Base Surplus (WAR × $8M - Salary)
  + Position Flexibility Bonus
  + Prospect Upside Bonus
```

### Depth Chart Adjustments (New)

```sql
Team-Specific Value = Adjusted Surplus Value × Depth Multiplier

WHERE Depth Multiplier =
  CASE
    WHEN is_position_weakness = 1
     AND new_player_war > current_starter_war
    THEN 1.3    -- 30% premium for addressing weakness

    WHEN has_strong_depth = 1
     AND new_player_war < current_starter_war
    THEN 0.7    -- 30% discount (redundant depth)

    ELSE 1.0    -- Neutral
  END
```

**Example**: 3 WAR shortstop, $15M surplus value

| Team Situation | Current SS WAR | Depth Multiplier | Team-Specific Value |
|----------------|----------------|------------------|---------------------|
| Mariners (weakness) | 1.0 WAR | 1.3× | **$19.5M** |
| Dodgers (strength) | 5.0 WAR | 0.7× | **$10.5M** |
| Neutral team | 3.0 WAR | 1.0× | **$15.0M** |

The same player is worth **nearly 2× more** to a team with a positional need.

## Positional Value Hierarchy

Not all positions are equally valuable. We use a position scarcity multiplier:

| Position | Scarcity Score | Rationale |
|----------|---------------|-----------|
| C        | 100           | Hardest to find quality players |
| SS       | 95            | Premium position + scarcity |
| CF       | 90            | Defensive importance |
| 2B       | 75            | Solid defense required |
| 3B       | 70            | Corner IF but athletic |
| LF/RF    | 50            | Easier to find |
| 1B       | 40            | Offense-first position |
| DH       | 20            | No defensive value |

This affects depth chart priorities:
- **Weaknesses at C/SS/CF are more critical** to address
- **Strong depth at 1B/DH is less valuable** as a trade chip

## Use Cases

### 1. Identifying Team Needs

```sql
SELECT
  team_code,
  depth_chart_position,
  starter_war,
  backup_war,
  depth_quality_score,
  is_position_weakness
FROM core_depth_charts
WHERE is_position_weakness = 1
ORDER BY depth_quality_score ASC
```

This identifies which teams need help at which positions.

### 2. Trade Matching

When evaluating a trade:

```sql
-- Team A gets Player X (SS, 3 WAR)
-- Check Team A's current SS depth:

SELECT
  player_name,
  depth_chart_role,
  proj_war,
  would_displace_player,
  would_displace_war,
  is_position_weakness
FROM core_depth_charts
WHERE team_code = 'SEA'
  AND depth_chart_position = 'SS'
ORDER BY depth_chart_role
```

If Team A has a weakness at SS, Player X is **highly valuable**.
If Team A has a 5 WAR SS, Player X is **redundant**.

### 3. Prospect Timing

For prospects in the minors:

```sql
-- Is there room for Prospect Y (2B) on MLB roster?

SELECT
  team_code,
  player_name,
  depth_chart_role,
  service_time_years,
  option_years_remaining
FROM core_depth_charts
WHERE team_code = 'SEA'
  AND depth_chart_position = '2B'
  AND is_on_40man = 1
```

If the team has:
- **Strong MLB starter + no options**: Trade the prospect (blocked)
- **Weak MLB starter + optionable backup**: Promote the prospect
- **Strong MLB starter + options**: Develop prospect, revisit next year

## Model Outputs

### core_depth_charts Table

Key columns:
- `position_depth_rank`: 1 = starter, 2 = backup, etc.
- `playing_time_multiplier`: Expected % of playing time
- `projected_war_adjusted`: WAR × playing time
- `depth_quality_score`: Team's depth at this position
- `is_position_weakness`: Flag for weak positions
- `has_strong_depth`: Flag for strong positions
- `would_displace_player`: Who loses playing time
- `would_displace_war`: Current value of displaced player

### Downstream Usage

This data feeds into:
- **mart_team_needs**: Summary of each team's positional needs
- **mart_trade_values_team_context**: Player values adjusted for team fit
- **sim_trade_validation**: Check if trades address needs

## Assumptions and Limitations

### Assumptions

1. **FanGraphs depth charts are accurate** - They generally are, but teams may have different plans
2. **Playing time is predictable** - Injuries and performance changes alter this
3. **Roles are static** - Players can win/lose jobs during the season
4. **Defense quality is constant** - Defensive metrics are noisy year-to-year

### Limitations

1. **Doesn't account for platoons** - Some players split time vs L/R
2. **Ignores defensive positional transitions** - SS moving to 2B affects value
3. **No injury probability** - Injury-prone players may get less playing time
4. **No performance variance** - Projections are point estimates, not ranges

### Future Enhancements

- **Platoon modeling**: Account for L/R splits and platoon situations
- **Injury adjustment**: Reduce expected playing time for injury-prone players
- **Defensive transitions**: Model players moving positions (e.g., SS → 2B with age)
- **Performance ranges**: Use projection systems' uncertainty ranges
- **In-season updates**: Refresh depth charts as season progresses

## References

- FanGraphs RosterResource: https://www.fangraphs.com/roster-resource
- Playing Time Methodology: [Internal - to be documented]
- Positional Value Framework: See [02_positional_flexibility.md]
