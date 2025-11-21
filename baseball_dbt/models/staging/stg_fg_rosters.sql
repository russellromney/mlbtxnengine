-- Standardized view of FanGraphs roster/depth chart data
--
-- This model cleans and standardizes the raw FanGraphs roster data,
-- providing depth chart positions, roster mechanics (options, service time),
-- and player performance data (projections and actuals).
--
-- IMPORTANT: This model uses season as a column for time-series data.
-- Each row represents a player in a specific season.

{{ config(materialized='view') }}

WITH roster_data AS (
    SELECT *
    FROM raw_fg_rosters
    WHERE
        -- Filter to MLB-level players only (exclude minor leaguers for now)
        type = 'mlb-sl'
        AND player_name IS NOT NULL
        -- Note: playerid can be NULL for prospects who haven't debuted (e.g., Justin Crawford)
),

-- Join with projections to fill in missing playerids
playerid_lookup AS (
    SELECT
        CAST(mlbam_id AS INTEGER) AS mlbam_id,
        player_id
    FROM {{ ref('stg_projections') }}
    WHERE player_id IS NOT NULL
    GROUP BY CAST(mlbam_id AS INTEGER), player_id
)

SELECT
    -- Identifiers (fill in missing playerid from projections)
    CAST(COALESCE(r.playerid, p.player_id) AS TEXT) AS player_id,
    r.mlbamid,
    r.player_name,
    r.teamid,
    r.team_code,
    r.season,  -- IMPORTANT: Year as a column, not in column names

    -- Depth Chart Information
    CAST(r.role AS INTEGER) AS depth_chart_role,  -- 1 = starter, 2 = backup, 3+ = depth
    r.position AS depth_chart_position,
    r.type AS roster_level,  -- mlb-sl, aaa-sl, etc.
    r.platoon,

    -- Roster Status
    CASE WHEN r.roster40 = 'Y' THEN 1 ELSE 0 END AS is_on_40man,
    CAST(r.options AS INTEGER) AS option_years_remaining,
    CAST(r.servicetime AS REAL) AS service_time_years,
    r.acquired AS acquisition_method,
    r.acquiredcode AS acquisition_code,

    -- Biographical
    CAST(r.age AS REAL) AS age,
    r.jnum AS jersey_number,
    r.bats,
    r.throws,
    r.drafted_year AS draft_year,
    r.draft_round,
    r.draft_pick,
    r.school,
    r.country,
    r.originalteam AS original_team,

    -- Injury Status
    CASE
        WHEN r.injurynotes IS NOT NULL AND r.injurynotes != '' THEN 1
        ELSE 0
    END AS is_injured,
    r.injurynotes AS injury_notes,
    r.injurydate AS injury_date,

    -- Projections (Steamer for next season)
    r.proj_PT AS proj_playing_time,
    r.proj_WAR AS proj_war,
    r.proj_bat_K_pct AS proj_k_pct,
    r.proj_bat_BB_pct AS proj_bb_pct,
    r.proj_bat_HR AS proj_hr,
    r.proj_bat_SB AS proj_sb,
    r.proj_bat_AVG AS proj_avg,
    r.proj_bat_OBP AS proj_obp,
    r.proj_bat_SLG AS proj_slg,
    r.proj_bat_wRC_plus AS proj_wrc_plus,

    -- Actual Performance (prior season)
    r.actual_PT AS actual_playing_time,
    r.actual_WAR AS actual_war,
    r.actual_bat_K_pct AS actual_k_pct,
    r.actual_bat_BB_pct AS actual_bb_pct,
    r.actual_bat_HR AS actual_hr,
    r.actual_bat_SB AS actual_sb,
    r.actual_bat_AVG AS actual_avg,
    r.actual_bat_OBP AS actual_obp,
    r.actual_bat_SLG AS actual_slg,
    r.actual_bat_wRC_plus AS actual_wrc_plus,
    r.actual_bat_PA AS actual_pa,

    -- Contact Quality Metrics (Statcast from actual season)
    r.actual_bat_Events AS actual_batted_ball_events,
    r.actual_bat_EV AS actual_exit_velocity,
    r.actual_bat_Barrel_pct AS actual_barrel_pct,
    r.actual_bat_HardHit_pct AS actual_hardhit_pct,

    -- Development Trajectory Indicators
    CASE
        WHEN r.actual_WAR IS NOT NULL AND r.proj_WAR IS NOT NULL
        THEN r.proj_WAR - r.actual_WAR
        ELSE NULL
    END AS war_projection_delta,  -- Positive = projected to improve

    CASE
        WHEN r.actual_bat_wRC_plus IS NOT NULL AND r.proj_bat_wRC_plus IS NOT NULL
        THEN r.proj_bat_wRC_plus - r.actual_bat_wRC_plus
        ELSE NULL
    END AS wrc_plus_projection_delta,

    -- Metadata
    r.loaddate,
    r.created_at

FROM roster_data r
LEFT JOIN playerid_lookup p
    ON r.mlbamid = p.mlbam_id
