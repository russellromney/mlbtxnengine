-- Calculate defensive competency scores and percentiles by position
-- Uses composite of OAA, DRS, UZR to determine defensive tier (elite -> poor)
{{ config(materialized='table') }}

WITH fielding_metrics AS (
    SELECT
        player_id,
        player_name,
        season,
        position,
        games,
        innings,
        drs,
        uzr,
        oaa,
        -- Composite defensive score (when OAA available, 2016+)
        CASE
            WHEN oaa IS NOT NULL THEN
                COALESCE(oaa, 0) * 0.4 + COALESCE(drs, 0) * 0.3 + COALESCE(uzr, 0) * 0.3
            ELSE
                -- Pre-2016: use DRS and UZR only
                COALESCE(drs, 0) * 0.5 + COALESCE(uzr, 0) * 0.5
        END as composite_score
    FROM {{ ref('stg_fielding') }}
    WHERE innings >= 20
),

-- Calculate career and recent performance
player_position_metrics AS (
    SELECT
        player_id,
        player_name,
        position,

        -- Recent (last 2 seasons for 2026 projections: 2024-2025)
        AVG(CASE WHEN season >= {{ var("target_season", 2026) }} - 2 THEN composite_score END) as recent_composite,
        SUM(CASE WHEN season >= {{ var("target_season", 2026) }} - 2 THEN games ELSE 0 END) as recent_games,

        -- Career (all available data 2010-2025)
        AVG(composite_score) as career_composite,
        SUM(games) as career_games,
        COUNT(DISTINCT season) as seasons_played

    FROM fielding_metrics
    GROUP BY player_id, player_name, position
    HAVING recent_games >= 20 OR career_games >= 100  -- Eligibility thresholds
),

-- Calculate weighted composite (70% recent, 30% career)
final_composite AS (
    SELECT
        *,
        COALESCE(
            recent_composite * 0.7 + career_composite * 0.3,
            career_composite  -- Fall back to career if no recent data
        ) as weighted_composite
    FROM player_position_metrics
),

-- Calculate percentiles within each position
position_percentiles AS (
    SELECT
        player_id,
        player_name,
        position,
        recent_games,
        career_games,
        seasons_played,
        weighted_composite,

        -- Calculate percentile rank within position (0-100)
        PERCENT_RANK() OVER (
            PARTITION BY position
            ORDER BY weighted_composite
        ) * 100 as defensive_percentile

    FROM final_composite
),

-- Assign defensive tiers based on percentiles
defensive_tiers AS (
    SELECT
        *,
        -- Map percentile to tier and multiplier
        CASE
            WHEN defensive_percentile >= 90 THEN 'Elite'
            WHEN defensive_percentile >= 75 THEN 'Above Average'
            WHEN defensive_percentile >= 25 THEN 'Average'
            WHEN defensive_percentile >= 10 THEN 'Below Average'
            ELSE 'Poor'
        END as defensive_tier,

        CASE
            WHEN defensive_percentile >= 90 THEN 1.0
            WHEN defensive_percentile >= 75 THEN 0.85
            WHEN defensive_percentile >= 25 THEN 0.7
            WHEN defensive_percentile >= 10 THEN 0.4
            ELSE 0.15
        END as defensive_multiplier

    FROM position_percentiles
)

SELECT
    player_id,
    player_name,
    position,
    recent_games,
    career_games,
    seasons_played,

    -- Defensive scores
    ROUND(weighted_composite, 2) as composite_defensive_score,
    ROUND(defensive_percentile, 1) as defensive_percentile,

    -- Tier classification
    defensive_tier,
    defensive_multiplier

FROM defensive_tiers
ORDER BY position, defensive_percentile DESC
