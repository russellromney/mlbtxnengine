# Tier 2 Factor Integration Plan

## ✅ INTEGRATION STATUS (Updated: Nov 21, 2025)

### Completed Factors
1. ✅ **Factor #12: Baserunning** (additive) - Integrated
2. ✅ **Factor #13: Performance History** (multiplicative) - Integrated
3. ✅ **Factor #14: Arm Strength** (additive) - Integrated
4. ✅ **Factor #15: Positional Flexibility** (additive) - Integrated
5. ✅ **Factor #16: Defensive Competency** (multiplicative on position scarcity) - Integrated
6. ✅ **Factor #17: Contact Quality** (additive, talent vs results gap) - Integrated

### Team-Context Factors (Moved to separate model)
- ⏸️ **Prospect Blocking** - Removed from ceteris paribus valuation (will use in team context model)
- ⏸️ **Rule 5 Draft Trade Urgency** - Removed from ceteris paribus valuation (eligibility data retained)

---

## Original Summary
Integrating 3 new Tier 2 factors into `mart_player_valuations_integrated.sql`:
1. **Baserunning** (additive adjustment)
2. **Performance History** (multiplicative adjustment - track record reliability)
3. **Arm Strength** (additive adjustment)

Note: Service time/team control already exists as Factor #11

---

## Step 1: Add 3 New CTEs

**Location**: After line ~370, before `prospect_blocking_adjustments`

```sql
-- TIER 2 FACTOR: Baserunning Value
-- Elite baserunners add 0.5-1.0 WAR through BsR (baserunning runs above average)
-- Values: Elite ~$4-6M, Above avg ~$2-3M, Average ~$0, Poor ~-$2M
baserunning_adjustments AS (
    SELECT
        player_id,
        player_name,
        baserunning_value_adjustment,
        baserunning_tier,
        age_adjusted_bsr_war,
        blended_bsr
    FROM {{ ref('core_baserunning') }}
),

-- TIER 2 FACTOR: Performance History (Track Record)
-- Established players (3+ years) get premium, rookies get discount
-- This is MULTIPLICATIVE not additive
-- Values: Elite track record 1.10×, Established 1.05×, Developing 1.00×, Limited 0.90×, Unproven 0.80×
performance_history_adjustments AS (
    SELECT
        player_id,
        player_name,
        player_type,
        track_record_multiplier,
        consistency_multiplier,
        track_record_tier,
        seasons_played,
        reliability_score
    FROM {{ ref('core_performance_history') }}
),

-- TIER 2 FACTOR: Arm Strength
-- Elite throwing arms (OF, C, SS) add 0.3-0.6 WAR
-- Values: Elite arm ~$3-5M, Above avg ~$1-3M, Average ~$0, Poor ~-$1M
arm_strength_adjustments AS (
    SELECT
        player_id,
        player_name,
        arm_value_adjustment,
        arm_tier,
        position_arm_relevance,
        adjusted_arm_value,
        primary_position
    FROM {{ ref('core_arm_strength') }}
),
```

---

## Step 2: Update Header Comments

**Location**: Lines 10-21

Add these lines:
```sql
-- ✅ Factor #12: Baserunning Value (Tier 2)
-- ✅ Factor #13: Performance History/Track Record (Tier 2, multiplicative)
-- ✅ Factor #14: Arm Strength (Tier 2)
```

---

## Step 3: Add Columns to `integrated_values` CTE

**Location**: Around line 480, after prospect_blocking columns

```sql
        -- TIER 2 Factor: Baserunning
        COALESCE(br.baserunning_value_adjustment, 0) as baserunning_adjustment,
        br.baserunning_tier,
        br.age_adjusted_bsr_war,
        br.blended_bsr,

        -- TIER 2 Factor: Performance History (multiplicative)
        COALESCE(ph.track_record_multiplier, 1.0) as track_record_multiplier,
        COALESCE(ph.consistency_multiplier, 1.0) as consistency_multiplier,
        ph.track_record_tier,
        ph.seasons_played,
        ph.reliability_score,

        -- TIER 2 Factor: Arm Strength
        COALESCE(arm.arm_value_adjustment, 0) as arm_strength_adjustment,
        arm.arm_tier,
        arm.position_arm_relevance,
        arm.adjusted_arm_value,
```

---

## Step 4: Add 3 LEFT JOINs

**Location**: After line 563, before closing parenthesis of `integrated_values`

```sql
    LEFT JOIN baserunning_adjustments br
        ON COALESCE(bv.player_id, pr.player_id) = br.player_id
    LEFT JOIN performance_history_adjustments ph
        ON COALESCE(bv.player_id, pr.player_id) = ph.player_id
    LEFT JOIN arm_strength_adjustments arm
        ON COALESCE(bv.player_id, pr.player_id) = arm.player_id
```

---

## Step 5: Update `integrated_surplus_value` Calculation

**Location**: Lines 506-538 (the big CASE statement)

### In ALL branches (prospect and standard player), add:
```sql
+ COALESCE(br.baserunning_value_adjustment, 0)
+ COALESCE(arm.arm_value_adjustment, 0)
```

### Then multiply the ENTIRE result by performance history multipliers:
```sql
END) * COALESCE(tc.control_multiplier, 1.0)
     * COALESCE(ph.track_record_multiplier, 1.0)
     * COALESCE(ph.consistency_multiplier, 1.0)
     as integrated_surplus_value
```

**Note**: Performance history is multiplicative because it affects reliability of ALL other projections

---

## Step 6: Add Outputs to Final SELECT

**Location**: After line 591, in the final SELECT

```sql
    ROUND(baserunning_adjustment, 0) AS baserunning_adjustment,
    baserunning_tier,
    ROUND(age_adjusted_bsr_war, 2) AS baserunning_war,

    ROUND(arm_strength_adjustment, 0) AS arm_strength_adjustment,
    arm_tier,
    position_arm_relevance,

    ROUND(track_record_multiplier, 2) AS track_record_multiplier,
    ROUND(consistency_multiplier, 2) AS consistency_multiplier,
    track_record_tier,
    seasons_played,
    reliability_score,
```

---

## Testing Plan

After integration:
1. Run `uv run dbt run --select mart_player_valuations_integrated`
2. Check results for sample players:
   - Corbin Carroll (elite baserunner)
   - Mike Trout (elite track record)
   - Adolis García (elite arm strength)
3. Verify multipliers are applied correctly (track record should scale entire value)
4. Run full test suite
5. Compare before/after integrated_surplus_value for validation

---

## Validation Queries

```sql
-- Check baserunning impact
SELECT player_name, baserunning_adjustment, baserunning_tier, integrated_surplus_value
FROM mart_player_valuations_integrated
WHERE baserunning_adjustment IS NOT NULL
ORDER BY baserunning_adjustment DESC
LIMIT 10;

-- Check track record impact
SELECT player_name, track_record_multiplier, track_record_tier, integrated_surplus_value
FROM mart_player_valuations_integrated
WHERE track_record_multiplier IS NOT NULL
ORDER BY track_record_multiplier DESC
LIMIT 10;

-- Check arm strength impact
SELECT player_name, arm_strength_adjustment, arm_tier, integrated_surplus_value
FROM mart_player_valuations_integrated
WHERE arm_strength_adjustment IS NOT NULL
ORDER BY arm_strength_adjustment DESC
LIMIT 10;
```
