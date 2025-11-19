-- Clean MLB Pipeline prospect data
{{ config(materialized='view') }}

SELECT
    prospect_id,
    mlbam_id,
    player_name,
    rank,
    team_code,
    team_name,
    position,
    year as ranking_year,
    source,
    -- Note: MLB Pipeline API doesn't provide tool grades
    -- Only FanGraphs has those (Hit, Power, Run, Field, Arm)
    eta,
    school,
    CAST(is_drafted AS BOOLEAN) as is_drafted,
    birth_date,
    height,
    weight,
    bats,
    throws,
    created_at
FROM raw_prospect_rankings
WHERE source = 'mlb_pipeline'
  AND rank IS NOT NULL  -- Only ranked prospects
