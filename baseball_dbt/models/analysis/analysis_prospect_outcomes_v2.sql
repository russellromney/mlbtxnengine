-- Upside-focused prospect outcome analysis with Bayesian statistics
-- Teams chase stars, not averages - weight upside outcomes more heavily
{{ config(materialized='table') }}

WITH historical_prospects AS (
    -- Get prospects ranked 2017-2020 (5-8 years ago, should be in MLB now)
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        ranking_year,
        fv,
        mlb_rank,
        prospect_tier,
        -- Categorize FV
        CASE
            WHEN fv >= 60 THEN '60+ Elite'
            WHEN fv >= 55 THEN '55-60 High'
            WHEN fv >= 50 THEN '50-55 Solid'
            WHEN fv >= 45 THEN '45-50 Moderate'
            ELSE '40-45 Fringe'
        END as fv_tier,
        -- Check for grade inflation (earlier years may have inflated grades)
        CASE
            WHEN ranking_year <= 2018 THEN 'Early (2017-2018)'
            ELSE 'Recent (2019-2020)'
        END as era
    FROM {{ ref('stg_prospects_unified') }}
    WHERE ranking_year BETWEEN 2017 AND 2020
      AND source = 'fangraphs'  -- Use FanGraphs for FV grades
      AND fv IS NOT NULL
),

-- Map old prospect IDs to current IDs
id_mapping AS (
    SELECT
        old_player_id,
        current_player_id
    FROM {{ ref('stg_player_id_mapping') }}
),

-- Get actual MLB performance (batting + pitching) using CURRENT player_ids
current_performance AS (
    SELECT
        player_id,
        player_name,
        MAX(war) as peak_war,
        AVG(war) as avg_war,
        COUNT(*) as seasons_played
    FROM (
        SELECT player_id, player_name, war FROM raw_historical_batting WHERE season BETWEEN 2020 AND 2025
        UNION ALL
        SELECT player_id, player_name, war FROM raw_historical_pitching WHERE season BETWEEN 2020 AND 2025
    )
    GROUP BY player_id, player_name
),

outcomes AS (
    SELECT
        p.player_name,
        p.ranking_year,
        p.era,
        p.fv,
        p.fv_tier,
        p.mlb_rank,
        p.position,
        COALESCE(m.peak_war, 0) as peak_war,
        COALESCE(m.avg_war, 0) as avg_war,
        COALESCE(m.seasons_played, 0) as seasons_played,
        -- Success tiers
        CASE WHEN m.peak_war >= 5 THEN 1 ELSE 0 END as is_star,
        CASE WHEN m.peak_war >= 3 THEN 1 ELSE 0 END as is_impact_player,
        CASE WHEN m.peak_war >= 2 THEN 1 ELSE 0 END as is_mlb_regular,
        CASE WHEN m.peak_war >= 1 THEN 1 ELSE 0 END as is_contributor
    FROM historical_prospects p
    LEFT JOIN id_mapping map ON p.player_id = map.old_player_id
    LEFT JOIN current_performance m ON map.current_player_id = m.player_id
),

-- Rank outcomes within each FV tier for percentile calculations
ranked_outcomes AS (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY fv_tier ORDER BY peak_war) as war_rank,
        COUNT(*) OVER (PARTITION BY fv_tier) as tier_total
    FROM outcomes
),

-- Calculate basic stats and hit rates
tier_stats AS (
    SELECT
        fv_tier,
        COUNT(*) as total_prospects,

        -- Hit rates
        ROUND(100.0 * SUM(is_star) / COUNT(*), 1) as star_rate,
        ROUND(100.0 * SUM(is_impact_player) / COUNT(*), 1) as impact_rate,
        ROUND(100.0 * SUM(is_mlb_regular) / COUNT(*), 1) as regular_rate,
        ROUND(100.0 * SUM(is_contributor) / COUNT(*), 1) as contributor_rate,

        -- Mean and max
        ROUND(AVG(peak_war), 2) as mean_peak_war,
        ROUND(MAX(peak_war), 2) as max_war,

        -- Star examples
        GROUP_CONCAT(
            CASE WHEN is_star = 1
            THEN player_name || ' (' || ROUND(peak_war, 1) || ')'
            END,
            ', '
        ) as star_examples
    FROM outcomes
    GROUP BY fv_tier
),

-- Get percentile values using ranked outcomes
percentiles AS (
    SELECT
        fv_tier,
        -- Median (50th percentile)
        MAX(CASE WHEN war_rank >= CAST(tier_total * 0.50 AS INTEGER) AND war_rank <= CAST(tier_total * 0.51 AS INTEGER) THEN peak_war END) as median_war,
        -- 75th percentile
        MAX(CASE WHEN war_rank >= CAST(tier_total * 0.75 AS INTEGER) AND war_rank <= CAST(tier_total * 0.76 AS INTEGER) THEN peak_war END) as p75_war,
        -- 90th percentile
        MAX(CASE WHEN war_rank >= CAST(tier_total * 0.90 AS INTEGER) AND war_rank <= CAST(tier_total * 0.91 AS INTEGER) THEN peak_war END) as p90_war
    FROM ranked_outcomes
    GROUP BY fv_tier
)

SELECT
    ts.fv_tier,
    ts.total_prospects,

    -- Hit rates
    ts.star_rate || '%' as pct_became_star,
    ts.impact_rate || '%' as pct_became_impact,
    ts.regular_rate || '%' as pct_became_regular,

    -- WAR outcomes
    ts.mean_peak_war,
    ROUND(COALESCE(p.median_war, 0), 2) as median_peak_war,
    ROUND(COALESCE(p.p75_war, 0), 2) as p75_peak_war,
    ROUND(COALESCE(p.p90_war, 0), 2) as p90_peak_war,
    ts.max_war as max_peak_war,

    -- Traditional expected value (mean-based, undervalues upside)
    ROUND(ts.mean_peak_war * 8000000, 0) as traditional_ev,

    -- Upside-weighted expected value (Bayesian approach)
    -- Formula: 40% median + 30% p75 + 20% p90 + 10% star_rate×max
    -- This captures what teams actually chase - the upside potential
    ROUND(
        (COALESCE(p.median_war, 0) * 0.40 +
         COALESCE(p.p75_war, 0) * 0.30 +
         COALESCE(p.p90_war, 0) * 0.20 +
         (ts.star_rate / 100.0) * COALESCE(ts.max_war, 0) * 0.10
        ) * 8000000,
        0
    ) as upside_weighted_ev,

    -- Conservative expected value (median-based)
    ROUND(COALESCE(p.median_war, 0) * 8000000, 0) as conservative_ev,

    ts.star_examples

FROM tier_stats ts
LEFT JOIN percentiles p ON ts.fv_tier = p.fv_tier
ORDER BY
    CASE ts.fv_tier
        WHEN '60+ Elite' THEN 1
        WHEN '55-60 High' THEN 2
        WHEN '50-55 Solid' THEN 3
        WHEN '45-50 Moderate' THEN 4
        ELSE 5
    END
