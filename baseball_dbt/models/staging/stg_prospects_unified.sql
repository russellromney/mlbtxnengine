-- Unified prospect rankings from both sources
-- Combines MLB Pipeline (rank-focused) with FanGraphs (grade-focused)
{{ config(materialized='view') }}

WITH mlb_pipeline AS (
    SELECT
        NULL as player_id,  -- MLB Pipeline doesn't have FanGraphs player_id
        mlbam_id,
        player_name,
        rank as mlb_rank,
        team_code,
        position,
        ranking_year,
        'annual' as season_type,
        eta,
        NULL as fv,
        NULL as risk,
        NULL as hit_grade,
        NULL as power_grade,
        NULL as speed_grade
    FROM {{ ref('stg_prospects_mlb') }}
),

-- Get most recent FanGraphs data per player per year (prefer midseason/updated over preseason)
fg_ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY player_name, ranking_year
            ORDER BY CASE WHEN season = 'midseason' THEN 1 ELSE 2 END, fv DESC
        ) as season_rank
    FROM {{ ref('stg_prospects_fg') }}
),

fangraphs AS (
    SELECT
        player_id,  -- FanGraphs player_id
        NULL as mlbam_id,  -- FanGraphs uses their own player_id
        player_name,
        top_100_rank as mlb_rank,  -- Top 100 rank if applicable
        team_code,
        position,
        ranking_year,
        season as season_type,  -- 'preseason' or 'midseason'
        eta,
        fv,
        risk,
        hit_present as hit_grade,
        power_present as power_grade,
        speed_present as speed_grade
    FROM fg_ranked
    WHERE season_rank = 1  -- Most recent for each player/year
),

-- Combine both sources
combined AS (
    SELECT *, 'mlb_pipeline' as source FROM mlb_pipeline
    UNION ALL
    SELECT *, 'fangraphs' as source FROM fangraphs
)

SELECT
    player_id,
    player_name,
    team_code,
    position,
    ranking_year,
    source,
    season_type,
    mlb_rank,
    fv,
    risk,
    hit_grade,
    power_grade,
    speed_grade,
    eta,
    -- Create prospect tier
    CASE
        WHEN mlb_rank <= 10 OR fv >= 60 THEN 'Elite'
        WHEN mlb_rank <= 25 OR fv >= 55 THEN 'High'
        WHEN mlb_rank <= 50 OR fv >= 50 THEN 'Solid'
        WHEN mlb_rank <= 100 OR fv >= 45 THEN 'Moderate'
        ELSE 'Deep'
    END as prospect_tier
FROM combined
WHERE mlb_rank IS NOT NULL OR fv IS NOT NULL
