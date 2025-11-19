-- Position flexibility based on defensive hierarchy and cross-positional value
{{ config(materialized='table') }}

WITH position_history AS (
    SELECT
        player_id,
        player_name,
        season,
        position,
        innings,
        drs,
        uzr,
        oaa,
        -- Defensive tier classification
        CASE
            WHEN position IN ('C', 'SS', 'CF') THEN 1  -- Premium
            WHEN position IN ('2B', '3B') THEN 2       -- Above Average
            WHEN position IN ('LF', 'RF') THEN 3       -- Average
            WHEN position IN ('1B', 'DH') THEN 4       -- Below Average
            ELSE 5                                      -- Pitcher
        END as position_tier,
        -- Position group
        CASE
            WHEN position IN ('C', 'SS', '2B', '3B', '1B') THEN 'IF'
            WHEN position IN ('CF', 'LF', 'RF') THEN 'OF'
            WHEN position = 'DH' THEN 'DH'
            ELSE 'P'
        END as position_group,
        -- Defense quality (positive UZR = competent)
        CASE WHEN COALESCE(uzr, 0) >= 0 THEN 1 ELSE 0 END as is_competent,
        ROW_NUMBER() OVER (
            PARTITION BY player_id, season
            ORDER BY innings DESC
        ) as position_rank
    FROM {{ ref('stg_fielding') }}
),

player_position_summary AS (
    SELECT
        player_id,
        player_name,
        season,
        -- Primary position stats
        MAX(CASE WHEN position_rank = 1 THEN position END) as primary_position,
        MAX(CASE WHEN position_rank = 1 THEN position_tier END) as primary_tier,
        MAX(CASE WHEN position_rank = 1 THEN position_group END) as primary_group,
        MAX(CASE WHEN position_rank = 1 THEN innings END) as primary_innings,
        MAX(CASE WHEN position_rank = 1 THEN uzr END) as primary_uzr,
        -- Count positions played
        COUNT(DISTINCT position) as positions_played,
        -- Count distinct position groups
        COUNT(DISTINCT position_group) as position_groups,
        -- Best (lowest tier number) position played competently
        MIN(CASE WHEN is_competent = 1 THEN position_tier END) as best_competent_tier,
        -- Positions detail
        GROUP_CONCAT(
            position || ':' || CAST(ROUND(innings) AS INTEGER),
            ', '
        ) as position_detail,
        -- Check for cross-positional group ability (IF + OF)
        MAX(CASE WHEN position_group = 'IF' AND is_competent = 1 THEN 1 ELSE 0 END) as can_play_if,
        MAX(CASE WHEN position_group = 'OF' AND is_competent = 1 THEN 1 ELSE 0 END) as can_play_of,
        -- Check for premium position ability
        MAX(CASE WHEN position IN ('C', 'SS', 'CF') AND is_competent = 1 THEN 1 ELSE 0 END) as can_play_premium
    FROM position_history
    GROUP BY player_id, player_name, season
),

bonuses AS (
    SELECT
        *,
        -- Premium Position Mastery Bonus (+$3M)
        CASE WHEN can_play_premium = 1 THEN 3000000 ELSE 0 END as premium_position_bonus,
        -- Cross-Positional Group Bonus (+$5M) - IF + OF is extremely rare
        CASE WHEN can_play_if = 1 AND can_play_of = 1 THEN 5000000 ELSE 0 END as cross_group_bonus,
        -- Upward Mobility Bonus (+$2M per tier moved up)
        -- Only counts if you can play a MORE demanding position than primary
        CASE
            WHEN best_competent_tier < primary_tier THEN
                (primary_tier - best_competent_tier) * 2000000
            ELSE 0
        END as upward_mobility_bonus,
        -- Total flexibility bonus
        CASE WHEN can_play_premium = 1 THEN 3000000 ELSE 0 END
        + CASE WHEN can_play_if = 1 AND can_play_of = 1 THEN 5000000 ELSE 0 END
        + CASE
            WHEN best_competent_tier < primary_tier THEN
                (primary_tier - best_competent_tier) * 2000000
            ELSE 0
          END
        as total_flexibility_bonus
    FROM player_position_summary
)

SELECT
    player_id,
    player_name,
    season,
    primary_position,
    primary_tier,
    primary_group,
    primary_innings,
    primary_uzr,
    positions_played,
    position_groups,
    position_detail,
    best_competent_tier,
    can_play_premium,
    can_play_if,
    can_play_of,
    premium_position_bonus,
    cross_group_bonus,
    upward_mobility_bonus,
    total_flexibility_bonus,
    -- Categorize flexibility type
    CASE
        WHEN cross_group_bonus > 0 THEN 'Cross IF/OF'
        WHEN upward_mobility_bonus >= 4000000 THEN 'High Upward Mobility'
        WHEN upward_mobility_bonus > 0 THEN 'Upward Mobility'
        WHEN premium_position_bonus > 0 THEN 'Premium Position'
        WHEN positions_played >= 3 THEN 'Multi-Position (No Bonus)'
        ELSE 'Single Position'
    END as flexibility_type,
    -- Defensive quality tier
    CASE
        WHEN primary_uzr >= 10 THEN 'Elite Defender'
        WHEN primary_uzr >= 5 THEN 'Above Average'
        WHEN primary_uzr >= 0 THEN 'Average'
        WHEN primary_uzr >= -5 THEN 'Below Average'
        ELSE 'Poor Defender'
    END as defensive_tier
FROM bonuses
ORDER BY season DESC, total_flexibility_bonus DESC
