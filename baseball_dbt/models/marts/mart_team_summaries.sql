-- Team roster summaries: total value, tier counts, and depth analysis
{{ config(materialized='table') }}

WITH roster_counts AS (
    SELECT
        team,
        team_name,
        division,
        league,

        -- Total roster value
        SUM(value_millions * 1000000.0) as total_roster_value,
        COUNT(*) as total_players,

        -- Tier counts
        SUM(CASE WHEN roster_tier = 'Starter' THEN 1 ELSE 0 END) as starters_count,
        SUM(CASE WHEN roster_tier = 'Bench/Bullpen' THEN 1 ELSE 0 END) as bench_count,
        SUM(CASE WHEN roster_tier = '40-Man Depth' THEN 1 ELSE 0 END) as depth_count,
        SUM(CASE WHEN roster_tier = 'Top Prospect' THEN 1 ELSE 0 END) as top_prospects_count,
        SUM(CASE WHEN roster_tier = 'High Prospect' THEN 1 ELSE 0 END) as high_prospects_count,

        -- Value by tier
        SUM(CASE WHEN roster_tier = 'Starter' THEN value_millions * 1000000.0 ELSE 0 END) as starters_value,
        SUM(CASE WHEN roster_tier IN ('Bench/Bullpen', '40-Man Depth') THEN value_millions * 1000000.0 ELSE 0 END) as depth_value,
        SUM(CASE WHEN roster_tier IN ('Top Prospect', 'High Prospect') THEN value_millions * 1000000.0 ELSE 0 END) as prospects_value,

        -- WAR totals
        SUM(CASE WHEN war IS NOT NULL THEN war ELSE 0 END) as total_war,
        SUM(CASE WHEN roster_tier = 'Starter' AND war IS NOT NULL THEN war ELSE 0 END) as starter_war,

        -- Position groups
        SUM(CASE WHEN position IN ('C', '1B', '2B', '3B', 'SS') AND roster_tier = 'Starter' THEN 1 ELSE 0 END) as infield_starters,
        SUM(CASE WHEN position IN ('LF', 'CF', 'RF') AND roster_tier = 'Starter' THEN 1 ELSE 0 END) as outfield_starters,
        SUM(CASE WHEN position = 'P' AND roster_tier = 'Starter' THEN 1 ELSE 0 END) as rotation_count

    FROM {{ ref('mart_team_rosters') }}
    GROUP BY team, team_name, division, league
)

SELECT
    team,
    team_name,
    division,
    league,

    -- Total value metrics
    ROUND(total_roster_value / 1000000.0, 1) as total_value_millions,
    ROUND(starters_value / 1000000.0, 1) as starters_value_millions,
    ROUND(depth_value / 1000000.0, 1) as depth_value_millions,
    ROUND(prospects_value / 1000000.0, 1) as prospects_value_millions,

    -- Roster composition
    total_players,
    starters_count,
    bench_count,
    depth_count,
    top_prospects_count,
    high_prospects_count,

    -- Performance metrics
    ROUND(total_war, 1) as total_war,
    ROUND(starter_war, 1) as starter_war,
    ROUND(starter_war / NULLIF(starters_count, 0), 2) as avg_starter_war,

    -- Position breakdown
    infield_starters,
    outfield_starters,
    rotation_count,

    -- Roster strength indicators
    CASE
        WHEN total_war >= 40 THEN 'Elite'
        WHEN total_war >= 30 THEN 'Strong'
        WHEN total_war >= 20 THEN 'Average'
        ELSE 'Weak'
    END as roster_strength,

    CASE
        WHEN prospects_value >= 50000000 THEN 'Elite Farm'
        WHEN prospects_value >= 30000000 THEN 'Strong Farm'
        WHEN prospects_value >= 15000000 THEN 'Average Farm'
        ELSE 'Weak Farm'
    END as farm_system_strength

FROM roster_counts
ORDER BY total_war DESC
