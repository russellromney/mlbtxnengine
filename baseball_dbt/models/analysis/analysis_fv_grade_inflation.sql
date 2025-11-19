-- Check if FanGraphs FV grades became more conservative over time
-- FanGraphs acknowledged their early grades were too optimistic
{{ config(materialized='table') }}

WITH historical_prospects AS (
    SELECT
        player_name,
        ranking_year,
        fv,
        CASE
            WHEN fv >= 60 THEN '60+ Elite'
            WHEN fv >= 55 THEN '55-60 High'
            WHEN fv >= 50 THEN '50-55 Solid'
            WHEN fv >= 45 THEN '45-50 Moderate'
            ELSE '40-45 Fringe'
        END as fv_tier,
        -- Group by era to detect grade inflation
        CASE
            WHEN ranking_year = 2017 THEN '2017'
            WHEN ranking_year = 2018 THEN '2018'
            WHEN ranking_year = 2019 THEN '2019'
            WHEN ranking_year = 2020 THEN '2020'
        END as ranking_year_group
    FROM {{ ref('stg_prospects_unified') }}
    WHERE ranking_year BETWEEN 2017 AND 2020
      AND source = 'fangraphs'
      AND fv IS NOT NULL
),

current_performance AS (
    SELECT
        player_name,
        MAX(war) as peak_war
    FROM (
        SELECT player_name, war FROM raw_historical_batting WHERE season BETWEEN 2020 AND 2025
        UNION ALL
        SELECT player_name, war FROM raw_historical_pitching WHERE season BETWEEN 2020 AND 2025
    )
    GROUP BY player_name
),

outcomes AS (
    SELECT
        p.ranking_year_group,
        p.fv_tier,
        p.player_name,
        COALESCE(m.peak_war, 0) as peak_war,
        CASE WHEN m.peak_war >= 5 THEN 1 ELSE 0 END as is_star,
        CASE WHEN m.peak_war >= 3 THEN 1 ELSE 0 END as is_impact,
        CASE WHEN m.peak_war >= 2 THEN 1 ELSE 0 END as is_regular
    FROM historical_prospects p
    LEFT JOIN current_performance m ON p.player_name = m.player_name
)

SELECT
    ranking_year_group as year,
    fv_tier,
    COUNT(*) as total_prospects,

    -- Hit rates
    ROUND(100.0 * SUM(is_star) / COUNT(*), 1) as star_rate,
    ROUND(100.0 * SUM(is_impact) / COUNT(*), 1) as impact_rate,
    ROUND(100.0 * SUM(is_regular) / COUNT(*), 1) as regular_rate,

    -- Average outcome
    ROUND(AVG(peak_war), 2) as avg_peak_war,

    -- Grade inflation indicator (avg WAR for this FV tier)
    -- Lower avg WAR in later years = grade deflation (got more conservative)
    ROUND(AVG(peak_war) * 8000000, 0) as realized_value

FROM outcomes
GROUP BY ranking_year_group, fv_tier
ORDER BY
    ranking_year_group,
    CASE fv_tier
        WHEN '60+ Elite' THEN 1
        WHEN '55-60 High' THEN 2
        WHEN '50-55 Solid' THEN 3
        WHEN '45-50 Moderate' THEN 4
        ELSE 5
    END
