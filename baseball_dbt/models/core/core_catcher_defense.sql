-- Catcher-specific defensive value (framing, throwing, blocking)
--
-- Combines catcher-specific defensive metrics not captured in standard fielding:
-- - Framing: Getting called strikes on borderline pitches (frm)
-- - Throwing: Preventing stolen bases (r_sb)
-- - Blocking: Preventing passed balls/wild pitches (r_sz)
-- - Double plays: Getting outs on bunt attempts, etc (r_gdp)
--
-- Uses 2-year average for stability
-- Minimum threshold: 80 innings over 2 years (~5 games/year)
-- Converts runs to WAR using 10:1 ratio

{{ config(materialized='table') }}

WITH recent_catcher_defense AS (
    SELECT
        player_id,
        mlbam_id,
        player_name,

        -- 2-year averages
        AVG(frm) as avg_framing_runs_2yr,
        AVG(r_sb) as avg_sb_runs_2yr,
        AVG(r_sz) as avg_blocking_runs_2yr,
        AVG(r_gdp) as avg_gdp_runs_2yr,

        -- Metadata
        SUM(innings) as total_innings_2yr,
        AVG(games) as avg_games_2yr,
        MAX(season) as most_recent_season,
        MAX(team_code) as most_recent_team

    FROM {{ ref('stg_fielding') }}
    WHERE position = 'C'
      AND season >= 2023  -- 2-year window (2023-2024)
    GROUP BY player_id, mlbam_id, player_name
    HAVING total_innings_2yr >= 80  -- At least 80 innings over 2 years (~5 games/year)
)

SELECT
    player_id,
    mlbam_id,
    player_name,
    most_recent_team,
    most_recent_season,

    -- Raw runs (2-year average)
    ROUND(avg_framing_runs_2yr, 1) as framing_runs_2yr,
    ROUND(avg_sb_runs_2yr, 1) as sb_runs_2yr,
    ROUND(avg_blocking_runs_2yr, 1) as blocking_runs_2yr,
    ROUND(avg_gdp_runs_2yr, 1) as gdp_runs_2yr,

    -- Total catcher-specific runs
    ROUND(
        COALESCE(avg_framing_runs_2yr, 0) +
        COALESCE(avg_sb_runs_2yr, 0) +
        COALESCE(avg_blocking_runs_2yr, 0) +
        COALESCE(avg_gdp_runs_2yr, 0),
        1
    ) as total_catcher_runs_2yr,

    -- Convert to WAR (10 runs = 1 WAR)
    ROUND(COALESCE(avg_framing_runs_2yr, 0) / 10.0, 2) as framing_war,
    ROUND(COALESCE(avg_sb_runs_2yr, 0) / 10.0, 2) as sb_war,
    ROUND(COALESCE(avg_blocking_runs_2yr, 0) / 10.0, 2) as blocking_war,
    ROUND(COALESCE(avg_gdp_runs_2yr, 0) / 10.0, 2) as gdp_war,
    ROUND(
        (
            COALESCE(avg_framing_runs_2yr, 0) +
            COALESCE(avg_sb_runs_2yr, 0) +
            COALESCE(avg_blocking_runs_2yr, 0) +
            COALESCE(avg_gdp_runs_2yr, 0)
        ) / 10.0,
        2
    ) as total_catcher_war,

    -- Framing tier (primary skill)
    CASE
        WHEN avg_framing_runs_2yr >= 15 THEN 'elite_framer'
        WHEN avg_framing_runs_2yr >= 8 THEN 'plus_framer'
        WHEN avg_framing_runs_2yr >= 0 THEN 'average_framer'
        WHEN avg_framing_runs_2yr >= -8 THEN 'below_avg_framer'
        ELSE 'poor_framer'
    END as framing_tier,

    -- Overall catcher defense tier
    CASE
        WHEN (
            COALESCE(avg_framing_runs_2yr, 0) +
            COALESCE(avg_sb_runs_2yr, 0) +
            COALESCE(avg_blocking_runs_2yr, 0) +
            COALESCE(avg_gdp_runs_2yr, 0)
        ) >= 20 THEN 'elite_defender'
        WHEN (
            COALESCE(avg_framing_runs_2yr, 0) +
            COALESCE(avg_sb_runs_2yr, 0) +
            COALESCE(avg_blocking_runs_2yr, 0) +
            COALESCE(avg_gdp_runs_2yr, 0)
        ) >= 10 THEN 'plus_defender'
        WHEN (
            COALESCE(avg_framing_runs_2yr, 0) +
            COALESCE(avg_sb_runs_2yr, 0) +
            COALESCE(avg_blocking_runs_2yr, 0) +
            COALESCE(avg_gdp_runs_2yr, 0)
        ) >= 0 THEN 'average_defender'
        WHEN (
            COALESCE(avg_framing_runs_2yr, 0) +
            COALESCE(avg_sb_runs_2yr, 0) +
            COALESCE(avg_blocking_runs_2yr, 0) +
            COALESCE(avg_gdp_runs_2yr, 0)
        ) >= -10 THEN 'below_avg_defender'
        ELSE 'poor_defender'
    END as catcher_defense_tier,

    -- Workload
    ROUND(total_innings_2yr, 1) as total_innings_2yr,
    ROUND(avg_games_2yr, 1) as avg_games_2yr

FROM recent_catcher_defense
ORDER BY total_catcher_war DESC
