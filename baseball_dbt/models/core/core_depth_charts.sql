-- Team depth charts with playing time projections and organizational depth analysis
--
-- This model analyzes each team's depth chart to determine:
-- - Who is the starter, backup, and depth at each position
-- - Playing time multipliers based on depth chart role
-- - Organizational depth scores by position
-- - Replacement/blocking scenarios

{{ config(materialized='table') }}

WITH roster_with_projections AS (
    SELECT
        r.*,
        -- Join to our existing projection data for consistency
        p.war as steamer_war,
        p.pa as steamer_pa
    FROM {{ ref('stg_fg_rosters') }} r
    LEFT JOIN {{ ref('stg_projections') }} p
        ON r.mlbamid = CAST(p.mlbam_id AS INTEGER)
        AND p.projection_season = r.season
        AND p.system_id = 'steamer'
    WHERE r.roster_level = 'mlb-sl'  -- MLB players only
),

-- Calculate depth chart position and playing time multipliers
depth_chart_roles AS (
    SELECT
        *,
        -- Playing time multiplier based on depth chart role
        CASE depth_chart_role
            WHEN 1 THEN 1.0    -- Starter: full playing time
            WHEN 2 THEN 0.6    -- Backup: ~60% playing time
            WHEN 3 THEN 0.3    -- Depth piece: ~30% playing time
            ELSE 0.15          -- Deep depth: minimal playing time
        END as playing_time_multiplier,

        -- Adjusted WAR based on expected playing time
        COALESCE(proj_war, 0) *
        CASE depth_chart_role
            WHEN 1 THEN 1.0
            WHEN 2 THEN 0.6
            WHEN 3 THEN 0.3
            ELSE 0.15
        END as projected_war_adjusted,

        -- Rank players within each team/position by depth chart role
        ROW_NUMBER() OVER (
            PARTITION BY teamid, depth_chart_position
            ORDER BY depth_chart_role, COALESCE(proj_war, 0) DESC
        ) as position_depth_rank

    FROM roster_with_projections
),

-- Calculate organizational depth scores for each team/position
positional_depth AS (
    SELECT
        teamid,
        team_code,
        depth_chart_position,

        -- Count players at each role
        COUNT(*) as total_players_at_position,
        SUM(CASE WHEN depth_chart_role = 1 THEN 1 ELSE 0 END) as num_starters,
        SUM(CASE WHEN depth_chart_role = 2 THEN 1 ELSE 0 END) as num_backups,
        SUM(CASE WHEN depth_chart_role >= 3 THEN 1 ELSE 0 END) as num_depth,

        -- Aggregate WAR at position
        SUM(projected_war_adjusted) as total_war_at_position,
        AVG(CASE WHEN depth_chart_role = 1 THEN proj_war END) as starter_war,
        AVG(CASE WHEN depth_chart_role = 2 THEN proj_war END) as backup_war,

        -- Depth quality score: weighted sum of player quality
        SUM(
            COALESCE(proj_war, 0) *
            CASE depth_chart_role
                WHEN 1 THEN 1.0
                WHEN 2 THEN 0.5
                WHEN 3 THEN 0.25
                ELSE 0.1
            END
        ) as depth_quality_score,

        -- Is this position a weakness? (starter WAR < 2.0)
        CASE
            WHEN AVG(CASE WHEN depth_chart_role = 1 THEN proj_war END) < 2.0 THEN 1
            ELSE 0
        END as is_position_weakness,

        -- Is this position deep? (3+ players, good backup)
        CASE
            WHEN COUNT(*) >= 3
             AND AVG(CASE WHEN depth_chart_role = 2 THEN proj_war END) >= 1.0
            THEN 1
            ELSE 0
        END as has_strong_depth

    FROM depth_chart_roles
    GROUP BY teamid, team_code, depth_chart_position
),

-- Join depth charts with positional depth scores
final_depth_charts AS (
    SELECT
        dc.*,
        pd.total_players_at_position,
        pd.num_starters,
        pd.num_backups,
        pd.num_depth,
        pd.total_war_at_position,
        pd.starter_war,
        pd.backup_war,
        pd.depth_quality_score,
        pd.is_position_weakness,
        pd.has_strong_depth,

        -- Player displacement: who would lose playing time?
        LAG(player_name) OVER (
            PARTITION BY dc.teamid, dc.depth_chart_position
            ORDER BY position_depth_rank
        ) as would_displace_player,

        LAG(proj_war) OVER (
            PARTITION BY dc.teamid, dc.depth_chart_position
            ORDER BY position_depth_rank
        ) as would_displace_war,

        -- Depth chart status flags
        CASE WHEN depth_chart_role = 1 THEN 1 ELSE 0 END as is_starter,
        CASE WHEN depth_chart_role = 2 THEN 1 ELSE 0 END as is_backup,
        CASE WHEN depth_chart_role >= 3 THEN 1 ELSE 0 END as is_depth_piece

    FROM depth_chart_roles dc
    LEFT JOIN positional_depth pd
        ON dc.teamid = pd.teamid
        AND dc.depth_chart_position = pd.depth_chart_position
)

SELECT
    -- Player identifiers
    playerid,
    mlbamid,
    player_name,
    teamid,
    team_code,

    -- Depth chart info
    depth_chart_position,
    depth_chart_role,
    position_depth_rank,
    playing_time_multiplier,
    projected_war_adjusted,

    -- Roster mechanics
    is_on_40man,
    option_years_remaining,
    service_time_years,
    acquisition_method,

    -- Performance
    proj_war,
    proj_wrc_plus,
    actual_war,
    war_projection_delta,

    -- Biographical
    age,
    bats,
    throws,

    -- Injury status
    is_injured,
    injury_notes,

    -- Team positional context
    total_players_at_position,
    num_starters,
    num_backups,
    num_depth,
    starter_war,
    backup_war,
    depth_quality_score,
    is_position_weakness,
    has_strong_depth,

    -- Displacement analysis
    would_displace_player,
    would_displace_war,

    -- Flags
    is_starter,
    is_backup,
    is_depth_piece,

    -- Metadata
    season

FROM final_depth_charts

ORDER BY teamid, depth_chart_position, position_depth_rank
