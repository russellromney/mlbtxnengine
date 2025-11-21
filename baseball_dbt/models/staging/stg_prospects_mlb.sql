-- Clean MLB Pipeline prospect data
{{ config(materialized='view') }}

SELECT
    player_id as prospect_id,
    NULL as mlbam_id,  -- FanGraphs data doesn't have MLBAM ID
    player_name,
    rank,
    team_code,
    NULL as team_name,  -- Not in raw table
    position,
    year as ranking_year,
    source,
    -- Note: MLB Pipeline API doesn't provide tool grades
    -- Only FanGraphs has those (Hit, Power, Run, Field, Arm)
    eta,
    NULL as school,  -- Not in raw table
    NULL as is_drafted,  -- Not in raw table
    NULL as birth_date,  -- Not in raw table
    height,
    weight,
    bats,
    throws,
    created_at
FROM raw_fg_prospect_rankings
WHERE source = 'mlb_pipeline'
  AND rank IS NOT NULL  -- Only ranked prospects
