-- Durability (games played consistency)
--
-- Measures ability to stay on the field over multiple seasons
-- Uses 3-year window (2022-2024) to assess consistency
--
-- Key metrics:
-- - Average games played per season
-- - Standard deviation (lower = more consistent)
-- - Coefficient of variation (CV = stdev/mean, scale-independent)
-- - Games played rate vs full season (162 games)
--
-- Why this matters:
-- - Predictive signal: Durable players more valuable (on-field > on IL)
-- - Risk adjustment: Injury-prone players have volatility discount
-- - Aging curve: Durability often declines with age
-- - Contract structure: Durable players safer for long-term deals

{{ config(materialized='table') }}

WITH recent_games AS (
    SELECT
        player_id,
        player_name,
        season,
        g as games_played,
        pa as plate_appearances,
        team

    FROM raw_historical_batting
    WHERE season >= 2022  -- 3-year window (2022-2024)
      AND season <= 2024
      AND g > 0  -- Must have appeared in at least 1 game
),

player_durability AS (
    SELECT
        player_id,
        player_name,

        -- Games played metrics (3-year)
        AVG(games_played) as avg_games_3yr,

        -- Manual standard deviation calculation (SQLite doesn't have STDDEV)
        -- Formula: sqrt(avg(x²) - avg(x)²)
        SQRT(
            AVG(games_played * games_played) -
            (AVG(games_played) * AVG(games_played))
        ) as stddev_games_3yr,

        MIN(games_played) as min_games_3yr,
        MAX(games_played) as max_games_3yr,

        -- Plate appearances (proxy for playing time quality)
        AVG(plate_appearances) as avg_pa_3yr,

        -- Seasons played in window
        COUNT(DISTINCT season) as seasons_in_window,

        -- Most recent team/season
        MAX(season) as most_recent_season,
        MAX(CASE WHEN season = (SELECT MAX(season) FROM recent_games WHERE player_id = rg.player_id)
            THEN team END) as most_recent_team

    FROM recent_games rg
    GROUP BY player_id, player_name
    HAVING seasons_in_window >= 2  -- Must have played in at least 2 of 3 seasons
)

SELECT
    player_id,
    player_name,
    most_recent_team,
    most_recent_season,

    -- Raw metrics
    ROUND(avg_games_3yr, 1) as avg_games_3yr,
    ROUND(avg_pa_3yr, 1) as avg_pa_3yr,
    min_games_3yr,
    max_games_3yr,
    seasons_in_window,

    -- Consistency metrics
    ROUND(stddev_games_3yr, 1) as stddev_games_3yr,

    -- Coefficient of variation (CV = stdev/mean, scale-independent)
    -- Lower CV = more consistent
    ROUND(
        CASE
            WHEN avg_games_3yr > 0 THEN stddev_games_3yr / avg_games_3yr
            ELSE NULL
        END,
        3
    ) as cv_games_3yr,

    -- Games played rate (vs 162-game season)
    ROUND(avg_games_3yr / 162.0, 3) as games_played_rate,

    -- Durability score (0-100 scale)
    -- Combines games played rate (70% weight) + consistency (30% weight)
    -- Higher is better (more games, more consistent)
    ROUND(
        (
            -- Games played component (0-70 points)
            (avg_games_3yr / 162.0) * 70 +

            -- Consistency component (0-30 points, inverted CV)
            -- Low CV (consistent) = high points
            -- CV of 0.5 or higher = 0 points
            MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
        ),
        1
    ) as durability_score,

    -- Durability tier (easy filtering)
    CASE
        -- Iron man: 140+ games/year, low variance
        WHEN avg_games_3yr >= 140 AND (stddev_games_3yr / NULLIF(avg_games_3yr, 0)) <= 0.15 THEN 'iron_man'

        -- Durable: 120+ games/year
        WHEN avg_games_3yr >= 120 THEN 'durable'

        -- Average: 90-120 games/year
        WHEN avg_games_3yr >= 90 THEN 'average_durability'

        -- Injury-prone: 60-90 games/year
        WHEN avg_games_3yr >= 60 THEN 'injury_prone'

        -- Frequently injured: <60 games/year
        ELSE 'frequently_injured'
    END as durability_tier,

    -- Risk signal for contract valuation
    CASE
        WHEN avg_games_3yr >= 130 THEN 'low_risk'
        WHEN avg_games_3yr >= 100 THEN 'medium_risk'
        ELSE 'high_risk'
    END as durability_risk,

    -- Component-based durability value
    -- Captures: availability premium, contract risk reduction, playoff reliability, roster flexibility
    -- Iron man players (90+ score): +$2-3M premium (always available, zero roster risk)
    -- Durable (70-90): +$0.5-2M (reliable, low risk)
    -- Average (50-70): Near $0 (league average availability)
    -- Injury-prone (30-50): -$0.5M to -$1M (roster uncertainty, replacement costs)
    -- Frequently injured (<30): -$1M to -$2M (major roster risk, IL churning)
    CASE
        WHEN (
            -- Recalculate durability score for CASE
            (avg_games_3yr / 162.0) * 70 +
            MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
        ) >= 90 THEN
            -- Iron man: 140+ games, low variance
            -- Full premium: availability + zero risk + playoff reliability
            (2.0 + ((
                (avg_games_3yr / 162.0) * 70 +
                MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
            ) - 90) * 0.10) * 1000000
        WHEN (
            (avg_games_3yr / 162.0) * 70 +
            MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
        ) >= 70 THEN
            -- Durable: 120+ games
            -- Partial premium: reliable but not iron man
            (0.5 + ((
                (avg_games_3yr / 162.0) * 70 +
                MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
            ) - 70) * 0.075) * 1000000
        WHEN (
            (avg_games_3yr / 162.0) * 70 +
            MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
        ) >= 50 THEN
            -- Average durability: 90-120 games
            -- Near zero (no premium, no penalty)
            (0.0 + ((
                (avg_games_3yr / 162.0) * 70 +
                MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
            ) - 60) * 0.005) * 1000000
        WHEN (
            (avg_games_3yr / 162.0) * 70 +
            MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
        ) >= 30 THEN
            -- Injury-prone: 60-90 games
            -- Modest penalty: roster uncertainty
            (-0.5 + ((
                (avg_games_3yr / 162.0) * 70 +
                MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
            ) - 30) * 0.01) * 1000000
        ELSE
            -- Frequently injured: <60 games
            -- Significant penalty: major roster risk
            (-1.0 + ((
                (avg_games_3yr / 162.0) * 70 +
                MAX(0, (0.5 - COALESCE(stddev_games_3yr / NULLIF(avg_games_3yr, 0), 0.5)) * 60)
            ) - 0) * 0.01) * 1000000
    END as durability_value_component

FROM player_durability
ORDER BY durability_score DESC
