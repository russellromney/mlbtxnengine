-- Positional flexibility calculator adapted from Python model
-- Calculates flexibility premium based on defensive versatility and position value hierarchy
{{ config(materialized='table') }}

WITH position_value_hierarchy AS (
    -- Position scarcity values (from Python model)
    SELECT 'C' as position, 100 as position_value
    UNION ALL SELECT 'SS', 95
    UNION ALL SELECT 'CF', 90
    UNION ALL SELECT '2B', 75
    UNION ALL SELECT '3B', 70
    UNION ALL SELECT 'LF', 50
    UNION ALL SELECT 'RF', 50
    UNION ALL SELECT '1B', 40
    UNION ALL SELECT 'DH', 20
),

-- Get defensive competency for each player/position
defensive_competency AS (
    SELECT
        player_id,
        player_name,
        position,
        recent_games,
        career_games,
        defensive_tier,
        defensive_multiplier
    FROM {{ ref('core_defensive_competency') }}
),

-- Rank positions by usage (primary, secondary, tertiary)
ranked_positions AS (
    SELECT
        dc.*,
        ROW_NUMBER() OVER (
            PARTITION BY dc.player_id
            ORDER BY dc.recent_games DESC, dc.career_games DESC
        ) as position_rank,
        COUNT(*) OVER (PARTITION BY dc.player_id) as total_positions
    FROM defensive_competency dc
),

-- Join with position values and calculate weighted flexibility
position_values_weighted AS (
    SELECT
        rp.player_id,
        rp.player_name,
        rp.position,
        rp.position_rank,
        rp.total_positions,
        rp.recent_games,
        rp.career_games,
        rp.defensive_tier,
        rp.defensive_multiplier,
        pvh.position_value,

        -- Position weight (primary=1.0, secondary=0.6, tertiary=0.3)
        CASE
            WHEN rp.position_rank = 1 THEN 1.0
            WHEN rp.position_rank = 2 THEN 0.6
            WHEN rp.position_rank = 3 THEN 0.3
            ELSE 0.0
        END as position_weight,

        -- Adjusted position value (position scarcity × defensive competency)
        pvh.position_value * rp.defensive_multiplier as adjusted_position_value

    FROM ranked_positions rp
    LEFT JOIN position_value_hierarchy pvh
        ON rp.position = pvh.position
    WHERE rp.position_rank <= 3  -- Only consider top 3 positions
),

-- Calculate total flexibility score per player
player_flexibility_scores AS (
    SELECT
        player_id,
        player_name,
        total_positions,

        -- Primary position
        MAX(CASE WHEN position_rank = 1 THEN position END) as primary_position,
        MAX(CASE WHEN position_rank = 1 THEN adjusted_position_value END) as primary_position_value,
        MAX(CASE WHEN position_rank = 1 THEN defensive_tier END) as primary_defensive_tier,

        -- Total weighted flexibility score
        SUM(adjusted_position_value * position_weight) as total_flexibility_score,

        -- Flexibility premium (how much more than just primary position)
        (SUM(adjusted_position_value * position_weight) -
         MAX(CASE WHEN position_rank = 1 THEN adjusted_position_value END)) /
            NULLIF(MAX(CASE WHEN position_rank = 1 THEN adjusted_position_value END), 0)
        as flexibility_premium_pct,

        -- Positions played (for context multiplier logic)
        GROUP_CONCAT(
            CASE WHEN position_rank <= 3 THEN position END,
            ','
        ) as positions_played,

        -- Boolean flags for context multipliers
        MAX(CASE WHEN position IN ('C', 'SS', 'CF', '2B') THEN 1 ELSE 0 END) as can_play_premium,
        MAX(CASE WHEN position IN ('SS', '2B', '3B', '1B') THEN 1 ELSE 0 END) as can_play_if,
        MAX(CASE WHEN position IN ('CF', 'LF', 'RF') THEN 1 ELSE 0 END) as can_play_of

    FROM position_values_weighted
    GROUP BY player_id, player_name, total_positions
),

-- Calculate context multipliers (roster construction value)
context_adjusted AS (
    SELECT
        pfs.*,

        -- Simplified context multipliers (without team depth data)
        CASE
            -- Catcher who can play other positions = extremely rare/valuable
            WHEN primary_position = 'C' AND total_positions >= 2 THEN 1.5

            -- Premium middle infield flexibility (SS/2B/3B)
            WHEN primary_position IN ('SS', '2B', '3B') AND total_positions >= 2 THEN 1.3

            -- Cross IF/OF = very valuable
            WHEN can_play_if = 1 AND can_play_of = 1 THEN 1.4

            -- Multi-position middle IF + premium position
            WHEN positions_played LIKE '%SS%' AND positions_played LIKE '%CF%' THEN 1.4
            WHEN positions_played LIKE '%2B%' AND (positions_played LIKE '%LF%' OR positions_played LIKE '%RF%') THEN 1.3

            -- Outfield flexibility = moderately valuable
            WHEN primary_position IN ('CF', 'LF', 'RF') AND total_positions >= 2 THEN 1.1

            ELSE 1.0
        END as context_multiplier

    FROM player_flexibility_scores pfs
    WHERE total_positions >= 2  -- Only multi-position players get bonuses
)

SELECT
    player_id,
    player_name,
    primary_position,
    primary_defensive_tier,
    total_positions,
    positions_played,

    -- Flags
    can_play_premium,
    can_play_if,
    can_play_of,

    -- Flexibility metrics
    ROUND(total_flexibility_score, 1) as flexibility_score,
    ROUND(primary_position_value, 1) as primary_position_value,
    ROUND(flexibility_premium_pct * 100, 1) as flexibility_premium_pct,
    ROUND(context_multiplier, 2) as context_multiplier,

    -- Final adjusted premium (used to calculate WAR bonus)
    ROUND(flexibility_premium_pct * context_multiplier, 3) as adjusted_flexibility_premium,

    -- Flexibility type classification
    CASE
        WHEN total_positions >= 3 THEN 'Multi-Position'
        WHEN total_positions = 2 THEN 'Two-Position'
        ELSE 'Single Position'
    END as flexibility_type

FROM context_adjusted
ORDER BY adjusted_flexibility_premium DESC
