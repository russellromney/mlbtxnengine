-- Map old FanGraphs prospect IDs to current player IDs
-- FanGraphs changes player_ids over time, so we need this mapping
-- to join historical prospect data (2017-2020) to current MLB stats

{{ config(materialized='table') }}

WITH prospect_ids AS (
    -- Old IDs from prospect rankings
    SELECT DISTINCT
        player_id as old_player_id,
        player_name,
        team_code,
        position
    FROM raw_fg_prospect_rankings
    WHERE year <= 2020
),

current_ids AS (
    -- Current IDs from historical batting stats
    SELECT DISTINCT
        player_id as current_player_id,
        player_name,
        team,
        'BAT' as type
    FROM raw_historical_batting
    WHERE season >= 2020

    UNION

    -- Current IDs from historical pitching stats
    SELECT DISTINCT
        player_id as current_player_id,
        player_name,
        team,
        'PIT' as type
    FROM raw_historical_pitching
    WHERE season >= 2020
),

-- Join on name, use team/position to disambiguate when needed
mapped AS (
    SELECT
        p.old_player_id,
        p.player_name,
        c.current_player_id,
        p.team_code as prospect_team,
        c.team as current_team,
        p.position,
        c.type,
        -- Flag if there are multiple matches (name collision)
        COUNT(*) OVER (PARTITION BY p.old_player_id) as match_count,
        -- Prefer team match for disambiguation
        CASE
            WHEN p.team_code = c.team THEN 1
            ELSE 0
        END as team_match
    FROM prospect_ids p
    INNER JOIN current_ids c
        ON p.player_name = c.player_name
)

SELECT
    old_player_id,
    player_name,
    current_player_id,
    prospect_team,
    current_team,
    position,
    type,
    match_count,
    team_match,
    -- Mark uncertain mappings
    CASE
        WHEN match_count > 1 AND team_match = 0 THEN 1
        ELSE 0
    END as uncertain_mapping
FROM mapped
WHERE
    -- For multiple matches, prefer team match
    match_count = 1
    OR team_match = 1
ORDER BY player_name, old_player_id
