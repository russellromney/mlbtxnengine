-- Arm Strength Value (Tier 2 Factor #3)
--
-- Throwing arm metrics - most valuable for OF, SS, 2B, 3B, C
-- Strong arms prevent extra bases, get outs on throws, deter runners
--
-- Why this matters:
-- - Elite OF arm (e.g. Aaron Judge): +5-10 runs/year
-- - Elite SS arm (e.g. Bobby Witt Jr): +3-8 runs/year
-- - Elite C arm (throwing out runners): +5-15 runs/year
-- - Poor arms cost -5 to -10 runs/year
--
-- Formula: Arm runs → WAR (10 runs = 1 WAR) → dollars (WAR × $8M)
-- Use 3-year average for stability
--
-- Position multipliers:
-- - Catcher: Use r_sb (stolen base prevention) instead of arm
-- - CF/RF: 1.0× (most valuable)
-- - SS: 0.9× (important but less range-impacting)
-- - LF/2B/3B: 0.8× (valuable but less critical)
-- - 1B/DH: N/A (arm doesn't matter)

{{ config(materialized='table') }}

WITH recent_fielding AS (
    SELECT
        player_id,
        player_name,
        position,
        season,
        innings,
        arm,      -- Arm runs above average (OF, IF)
        r_sb      -- Stolen base runs (catchers)
    FROM raw_fielding_stats
    WHERE season BETWEEN 2022 AND 2024
        AND innings >= 100  -- Meaningful sample
        AND position IN ('CF', 'RF', 'LF', 'SS', '2B', '3B', 'C')
),

-- Average arm value by position for each player
player_arm_by_position AS (
    SELECT
        player_id,
        player_name,
        position,
        COUNT(DISTINCT season) as seasons_played,
        SUM(innings) as total_innings,

        -- Use r_sb for catchers, arm for everyone else
        CASE
            WHEN position = 'C' THEN AVG(COALESCE(r_sb, 0.0))
            ELSE AVG(COALESCE(arm, 0.0))
        END as avg_arm_value,

        -- Min sample threshold met
        CASE
            WHEN SUM(innings) >= 300 THEN 1
            ELSE 0
        END as sufficient_sample

    FROM recent_fielding
    GROUP BY player_id, player_name, position
),

-- Get primary position (most innings)
primary_positions AS (
    SELECT
        player_id,
        player_name,
        position,
        total_innings,
        ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY total_innings DESC) as position_rank
    FROM player_arm_by_position
    WHERE sufficient_sample = 1
),

-- Final calculations
arm_strength_calcs AS (
    SELECT
        pap.player_id,
        pap.player_name,
        pp.position as primary_position,
        pap.position,
        pap.seasons_played,
        pap.total_innings,
        pap.avg_arm_value,

        -- Position importance multiplier
        CASE pap.position
            WHEN 'CF' THEN 1.0   -- Center field: most valuable
            WHEN 'RF' THEN 1.0   -- Right field: most valuable
            WHEN 'C' THEN 1.1    -- Catcher: extremely valuable
            WHEN 'SS' THEN 0.9   -- Shortstop: important
            WHEN 'LF' THEN 0.8   -- Left field: less critical
            WHEN '2B' THEN 0.7   -- Second base: less critical
            WHEN '3B' THEN 0.7   -- Third base: less critical
            ELSE 0.5
        END as position_multiplier,

        -- Confidence adjustment based on sample size
        CASE
            WHEN pap.total_innings >= 1000 THEN 1.0   -- High confidence
            WHEN pap.total_innings >= 500 THEN 0.9    -- Moderate confidence
            WHEN pap.total_innings >= 300 THEN 0.8    -- Lower confidence
            ELSE 0.7                                   -- Minimal sample
        END as sample_confidence

    FROM player_arm_by_position pap
    LEFT JOIN primary_positions pp
        ON pap.player_id = pp.player_id
        AND pp.position_rank = 1
    WHERE pap.sufficient_sample = 1
)

SELECT
    player_id,
    player_name,
    primary_position,
    position,
    seasons_played,
    total_innings,
    avg_arm_value,
    position_multiplier,
    sample_confidence,

    -- Adjusted arm value (apply position and sample multipliers)
    (avg_arm_value * position_multiplier * sample_confidence) as adjusted_arm_value,

    -- Convert to WAR (10 runs = 1 WAR)
    ((avg_arm_value * position_multiplier * sample_confidence) / 10.0) as arm_war,

    -- Dollar value (WAR × $8M)
    ROUND(((avg_arm_value * position_multiplier * sample_confidence) / 10.0 * 8000000), 0) as arm_value_adjustment,

    -- Tier classification
    CASE
        WHEN (avg_arm_value * position_multiplier) >= 5.0 THEN 'elite'
        WHEN (avg_arm_value * position_multiplier) >= 2.5 THEN 'above_average'
        WHEN (avg_arm_value * position_multiplier) >= -1.0 THEN 'average'
        WHEN (avg_arm_value * position_multiplier) >= -3.0 THEN 'below_average'
        ELSE 'poor'
    END as arm_tier,

    -- Position relevance flag
    CASE
        WHEN position IN ('CF', 'RF', 'C') THEN 'high_value'
        WHEN position IN ('SS', 'LF') THEN 'medium_value'
        ELSE 'lower_value'
    END as position_arm_relevance

FROM arm_strength_calcs
ORDER BY adjusted_arm_value DESC
