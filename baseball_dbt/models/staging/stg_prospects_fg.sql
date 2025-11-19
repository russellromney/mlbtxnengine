-- Clean FanGraphs prospect data
{{ config(materialized='view') }}

SELECT
    player_id,
    player_name,
    rank as top_100_rank,
    org_rank,
    team_code,
    position,
    year as ranking_year,
    season,  -- 'preseason' or 'midseason'
    source,
    -- Future Value (overall grade, 40-80 scale)
    CAST(REPLACE(CAST(fv AS TEXT), '+', '') AS REAL) as fv,
    eta,
    risk,  -- 'Low', 'Med', 'High', 'Extreme'
    -- Tool grades (present ability, 20-80 scale)
    hit_present,
    game_present as power_present,  -- 'Game' power
    raw_present,  -- Raw power
    spd_present as speed_present,
    -- Demographics
    age,
    height,
    weight,
    bats,
    throws,
    created_at
FROM raw_fg_prospect_rankings
WHERE fv IS NOT NULL  -- Only graded prospects
