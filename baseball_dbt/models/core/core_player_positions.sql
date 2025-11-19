-- Calculate position flexibility scores for each player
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
        ROW_NUMBER() OVER (
            PARTITION BY player_id, season
            ORDER BY innings DESC
        ) as position_rank
    FROM {{ ref('stg_fielding') }}
),

position_aggregates AS (
    SELECT
        player_id,
        player_name,
        season,
        -- Primary position (most innings)
        MAX(CASE WHEN position_rank = 1 THEN position END) as primary_position,
        MAX(CASE WHEN position_rank = 1 THEN innings END) as primary_innings,
        MAX(CASE WHEN position_rank = 1 THEN uzr END) as primary_uzr,
        -- Count distinct positions played
        COUNT(DISTINCT position) as positions_played,
        -- List all positions
        GROUP_CONCAT(
            position || ':' || CAST(ROUND(innings) AS INTEGER),
            ', '
        ) as position_detail,
        -- Flexibility score calculation:
        -- Weight positions by innings and defensive quality
        -- Primary position = 1.0x, secondary = 0.7x, tertiary+ = 0.4x
        -- Bonus for good defense (positive UZR)
        SUM(
            CASE
                WHEN position_rank = 1 THEN innings * 1.0
                WHEN position_rank = 2 THEN innings * 0.7
                ELSE innings * 0.4
            END * (1.0 + COALESCE(uzr, 0) / 100.0)  -- UZR bonus/penalty
        ) / 1000.0 as flexibility_score
    FROM position_history
    GROUP BY player_id, player_name, season
)

SELECT
    player_id,
    player_name,
    season,
    primary_position,
    primary_innings,
    primary_uzr,
    positions_played,
    position_detail,
    ROUND(flexibility_score, 2) as flexibility_score,
    -- Position flexibility tier
    CASE
        WHEN positions_played >= 4 THEN 'Elite Utility'
        WHEN positions_played = 3 THEN 'High Flexibility'
        WHEN positions_played = 2 THEN 'Moderate Flexibility'
        ELSE 'Single Position'
    END as flexibility_tier,
    -- Defensive quality tier
    CASE
        WHEN primary_uzr >= 10 THEN 'Elite Defender'
        WHEN primary_uzr >= 5 THEN 'Above Average'
        WHEN primary_uzr >= 0 THEN 'Average'
        WHEN primary_uzr >= -5 THEN 'Below Average'
        ELSE 'Poor Defender'
    END as defensive_tier
FROM position_aggregates
ORDER BY season DESC, flexibility_score DESC
