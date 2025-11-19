-- Positional flexibility calculator adapted from Python model
-- Calculates WAR bonus based on defensive versatility and roster construction value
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
    UNION ALL SELECT 'P', 0  -- Pitchers don't get flexibility bonus
),

-- Get player position history from fielding data
player_position_history AS (
    SELECT
        player_id,
        player_name,
        position,
        season,
        innings,
        -- Approximate games (9 innings = 1 game)
        ROUND(innings / 9.0, 0) as games
    FROM {{ ref('stg_fielding') }}
    WHERE season >= {{ var("target_season", 2026) }} - 2  -- Last 2 years
),

-- Determine eligible positions (20+ recent games)
eligible_positions AS (
    SELECT
        player_id,
        player_name,
        position,
        SUM(games) as recent_games,
        SUM(innings) as total_innings
    FROM player_position_history
    WHERE position != 'P'  -- Exclude pitcher fielding
    GROUP BY player_id, player_name, position
    HAVING SUM(games) >= 20  -- Minimum 20 games
),

-- Rank positions by usage (primary, secondary, tertiary)
ranked_positions AS (
    SELECT
        ep.*,
        ROW_NUMBER() OVER (
            PARTITION BY ep.player_id
            ORDER BY ep.recent_games DESC
        ) as position_rank,
        COUNT(*) OVER (PARTITION BY ep.player_id) as total_positions
    FROM eligible_positions ep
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
        pvh.position_value,

        -- Position weight (primary=1.0, secondary=0.6, tertiary=0.3)
        CASE
            WHEN rp.position_rank = 1 THEN 1.0
            WHEN rp.position_rank = 2 THEN 0.6
            WHEN rp.position_rank = 3 THEN 0.3
            ELSE 0.0
        END as position_weight,

        -- Defensive competency multiplier (simplified - would use OAA/DRS/UZR in full model)
        -- For now, assume average (0.7) unless we have fielding metrics
        0.7 as defensive_multiplier,

        -- Adjusted position value
        pvh.position_value * 0.7 as adjusted_position_value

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

        -- Total weighted flexibility score
        SUM(adjusted_position_value * position_weight) as total_flexibility_score,

        -- Flexibility premium (how much more than just primary position)
        (SUM(adjusted_position_value * position_weight) - MAX(CASE WHEN position_rank = 1 THEN adjusted_position_value END)) /
            NULLIF(MAX(CASE WHEN position_rank = 1 THEN adjusted_position_value END), 0) as flexibility_premium_pct,

        -- Positions played
        GROUP_CONCAT(
            CASE WHEN position_rank <= 3 THEN position END,
            ', '
        ) as positions_played

    FROM position_values_weighted
    GROUP BY player_id, player_name, total_positions
),

-- Calculate context multipliers (simplified without team depth data)
context_adjusted AS (
    SELECT
        pfs.*,

        -- Base context multiplier (would include team depth, injuries, etc.)
        -- For now, simplified:
        CASE
            -- Multi-position middle infield = very valuable
            WHEN total_positions >= 2 AND primary_position IN ('SS', '2B', '3B') THEN 1.3
            -- Catcher who can play other positions = extremely rare/valuable
            WHEN primary_position = 'C' AND total_positions >= 2 THEN 1.5
            -- Outfield flexibility = moderately valuable
            WHEN total_positions >= 2 AND primary_position IN ('CF', 'LF', 'RF') THEN 1.1
            -- Cross IF/OF = very valuable
            WHEN positions_played LIKE '%SS%' AND positions_played LIKE '%CF%' THEN 1.4
            WHEN positions_played LIKE '%2B%' AND (positions_played LIKE '%LF%' OR positions_played LIKE '%RF%') THEN 1.3
            ELSE 1.0
        END as context_multiplier,

        -- Calculate flexibility WAR bonus (capped at 15% of base WAR)
        -- Will apply to actual WAR in final join
        0.15 as max_war_bonus_pct

    FROM player_flexibility_scores pfs
)

SELECT
    player_id,
    player_name,
    primary_position,
    total_positions,
    positions_played,

    -- Flexibility metrics
    ROUND(total_flexibility_score, 1) as flexibility_score,
    ROUND(primary_position_value, 1) as primary_position_value,
    ROUND(flexibility_premium_pct * 100, 1) as flexibility_premium_pct,
    ROUND(context_multiplier, 2) as context_multiplier,

    -- Final adjusted premium
    ROUND(flexibility_premium_pct * context_multiplier, 3) as adjusted_flexibility_premium,
    max_war_bonus_pct,

    -- Flexibility type classification
    CASE
        WHEN total_positions >= 3 THEN 'Multi-Position'
        WHEN total_positions = 2 THEN 'Two-Position'
        ELSE 'Single Position'
    END as flexibility_type

FROM context_adjusted
ORDER BY adjusted_flexibility_premium DESC
