-- Track prospect pedigree with time decay
{{ config(materialized='table') }}

WITH prospect_rankings AS (
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        ranking_year,
        source,
        mlb_rank,
        fv,
        prospect_tier,
        -- Calculate years since ranked
        {{ var("target_season", 2026) }} - ranking_year as years_since_ranked
    FROM {{ ref('stg_prospects_unified') }}
),

prospect_scores AS (
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        ranking_year,
        source,
        mlb_rank,
        fv,
        prospect_tier,
        years_since_ranked,
        -- Base prospect value by tier
        CASE
            WHEN prospect_tier = 'Elite' THEN 100
            WHEN prospect_tier = 'High' THEN 75
            WHEN prospect_tier = 'Solid' THEN 50
            WHEN prospect_tier = 'Moderate' THEN 25
            ELSE 10
        END as base_score,
        -- Time decay: exponential decay with half-life ~2.3 years
        -- e^(-0.3 * years) means value halves every ~2.3 years
        CASE
            WHEN years_since_ranked <= 5 THEN
                EXP(-0.3 * years_since_ranked)
            ELSE 0  -- After 5 years, prospect status expired
        END as decay_factor,
        -- Calculate prospect upside score
        CASE
            WHEN prospect_tier = 'Elite' THEN 100
            WHEN prospect_tier = 'High' THEN 75
            WHEN prospect_tier = 'Solid' THEN 50
            WHEN prospect_tier = 'Moderate' THEN 25
            ELSE 10
        END * EXP(-0.3 * years_since_ranked) as prospect_upside_score
    FROM prospect_rankings
    WHERE years_since_ranked >= 0  -- Only past rankings
      AND years_since_ranked <= 5  -- Within 5-year window
),

-- Get best ranking for each player across all sources
player_best_prospect AS (
    SELECT
        player_id,
        player_name,
        MIN(mlb_rank) as best_rank,
        MAX(fv) as best_fv,
        MIN(ranking_year) as first_ranked,
        MAX(ranking_year) as last_ranked,
        MAX(prospect_upside_score) as max_prospect_upside,
        -- Aggregate sources (SQLite doesn't support DISTINCT with separator)
        GROUP_CONCAT(source) as ranked_by,
        -- Best tier achieved
        CASE
            WHEN MIN(mlb_rank) <= 10 OR MAX(fv) >= 60 THEN 'Elite'
            WHEN MIN(mlb_rank) <= 25 OR MAX(fv) >= 55 THEN 'High'
            WHEN MIN(mlb_rank) <= 50 OR MAX(fv) >= 50 THEN 'Solid'
            WHEN MIN(mlb_rank) <= 100 OR MAX(fv) >= 45 THEN 'Moderate'
            ELSE 'Deep'
        END as best_prospect_tier
    FROM prospect_scores
    GROUP BY player_id, player_name
)

SELECT
    player_id,
    player_name,
    best_rank,
    best_fv,
    best_prospect_tier,
    first_ranked,
    last_ranked,
    ranked_by,
    ROUND(max_prospect_upside, 2) as prospect_upside_score,
    -- Convert to dollar value bonus
    -- $100K per upside point
    ROUND(max_prospect_upside * 100000, 0) as prospect_upside_value,
    -- Categorize upside
    CASE
        WHEN max_prospect_upside >= 50 THEN 'Elite Upside'
        WHEN max_prospect_upside >= 30 THEN 'High Upside'
        WHEN max_prospect_upside >= 15 THEN 'Moderate Upside'
        WHEN max_prospect_upside >= 5 THEN 'Some Upside'
        ELSE 'Minimal Upside'
    END as upside_tier
FROM player_best_prospect
ORDER BY prospect_upside_score DESC
