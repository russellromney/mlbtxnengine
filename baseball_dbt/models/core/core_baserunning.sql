-- Baserunning Value (Tier 2 Factor #1)
--
-- BsR (baserunning runs above average) and stolen base value.
-- Elite baserunners add 0.5-1.0 WAR, poor baserunners cost 0.3-0.5 WAR.
-- Speed declines with age (30+).
--
-- Formula: BsR runs → WAR (10 runs = 1 WAR) → dollars (WAR × $8M)
-- Use blended projection + historical for stability.

{{ config(materialized='table') }}

WITH projected_bsr AS (
    SELECT
        player_id,
        player_name,
        team,
        bsr as projected_bsr,
        sb as projected_sb
    FROM raw_batting_projections
    WHERE projection_season = {{ var("target_season", 2026) }}
),

historical_bsr AS (
    SELECT
        player_id,
        AVG(bsr) as historical_bsr_avg,
        AVG(sb) as historical_sb_avg
    FROM raw_historical_batting
    WHERE season BETWEEN 2022 AND 2024
        AND pa >= 100
    GROUP BY player_id
),

-- Get most recent age from historical data
player_ages AS (
    SELECT
        player_id,
        MAX(age) as age  -- Use most recent age
    FROM raw_historical_batting
    WHERE season = 2024  -- Most recent complete season
    GROUP BY player_id
),

base_calculations AS (
    SELECT
        proj.player_id,
        proj.player_name,
        proj.team,
        COALESCE(ages.age, 25) as age,  -- Default to 25 if no historical data
        proj.projected_bsr,
        hist.historical_bsr_avg,
        proj.projected_sb,
        hist.historical_sb_avg,

        -- Blended BsR (weight historical if available, else use projection)
        CASE
            WHEN hist.historical_bsr_avg IS NOT NULL
            THEN (hist.historical_bsr_avg * 0.70) + (COALESCE(proj.projected_bsr, 0.0) * 0.30)
            ELSE COALESCE(proj.projected_bsr, 0.0)
        END as blended_bsr,

        -- Age adjustment (speed declines 30+)
        CASE
            WHEN COALESCE(ages.age, 25) <= 29 THEN 1.0
            WHEN COALESCE(ages.age, 25) <= 32 THEN 0.90
            ELSE 0.75
        END as age_adjustment

    FROM projected_bsr proj
    LEFT JOIN historical_bsr hist ON proj.player_id = hist.player_id
    LEFT JOIN player_ages ages ON proj.player_id = ages.player_id
)

SELECT
    player_id,
    player_name,
    team,
    age,
    projected_bsr,
    historical_bsr_avg,
    blended_bsr,

    -- Convert to WAR (10 runs = 1 WAR)
    (blended_bsr / 10.0) as baserunning_war,
    age_adjustment,

    -- Age-adjusted WAR
    ((blended_bsr / 10.0) * age_adjustment) as age_adjusted_bsr_war,

    -- Dollar value (WAR × $8M)
    ROUND(((blended_bsr / 10.0) * age_adjustment * 8000000), 0) as baserunning_value_adjustment,

    -- Tier classification
    CASE
        WHEN blended_bsr >= 3.0 THEN 'elite'
        WHEN blended_bsr >= 1.5 THEN 'above_average'
        WHEN blended_bsr >= -1.0 THEN 'average'
        WHEN blended_bsr >= -2.5 THEN 'below_average'
        ELSE 'poor'
    END as baserunning_tier,

    projected_sb,
    historical_sb_avg

FROM base_calculations

ORDER BY blended_bsr DESC
