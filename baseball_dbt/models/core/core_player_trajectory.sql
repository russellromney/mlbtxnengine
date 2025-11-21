-- Player development trajectory, platoon splits, and injury risk
--
-- Analyzes player trends to identify:
-- - Improving vs declining players (development trajectory)
-- - Platoon players (reduced value due to part-time usage)
-- - Injury-prone players (risk adjustment)

{{ config(materialized='table') }}

WITH player_data AS (
    SELECT
        playerid,
        mlbamid,
        player_name,
        teamid,
        team_code,
        depth_chart_position,
        depth_chart_role,
        age,
        bats,
        throws,

        -- Performance
        proj_war,
        proj_wrc_plus,
        actual_war,
        actual_wrc_plus,
        actual_pa,

        -- Development indicators
        war_projection_delta,
        wrc_plus_projection_delta,

        -- Platoon status
        platoon,

        -- Injury status
        is_injured,
        injury_notes,

        season

    FROM {{ ref('stg_fg_rosters') }}
),

-- Calculate development trajectory
trajectory_analysis AS (
    SELECT
        *,

        -- Age curve context: players typically peak 27-29
        CASE
            WHEN age < 24 THEN 'development'  -- Still improving
            WHEN age < 28 THEN 'peak'         -- Prime years
            WHEN age < 32 THEN 'maintenance'  -- Start of decline
            ELSE 'decline'                    -- Aging decline
        END as age_phase,

        -- Trajectory classification
        CASE
            WHEN war_projection_delta > 1.0 THEN 'strong_improvement'
            WHEN war_projection_delta > 0.3 THEN 'modest_improvement'
            WHEN war_projection_delta > -0.3 THEN 'stable'
            WHEN war_projection_delta > -1.0 THEN 'modest_decline'
            ELSE 'sharp_decline'
        END as trajectory_class,

        -- Development score (0-100)
        -- Positive = improving, Negative = declining
        CASE
            WHEN war_projection_delta IS NOT NULL THEN
                50 + (war_projection_delta * 10)  -- +1 WAR delta = +10 points
            ELSE 50  -- Neutral if no data
        END as development_score,

        -- Age-adjusted trajectory
        -- Young players improving is normal; old players improving is surprising
        CASE
            WHEN age < 27 AND war_projection_delta > 0.5 THEN 'expected_growth'
            WHEN age < 27 AND war_projection_delta < -0.5 THEN 'development_concern'
            WHEN age >= 30 AND war_projection_delta > 0.5 THEN 'surprising_growth'
            WHEN age >= 30 AND war_projection_delta < -0.5 THEN 'age_decline'
            ELSE 'normal'
        END as age_adjusted_trajectory,

        -- Improvement flags
        CASE
            WHEN age < 27
             AND war_projection_delta > 0.5
             AND proj_war >= 2.0
            THEN 1
            ELSE 0
        END as is_breakout_trajectory,

        CASE
            WHEN age >= 30
             AND war_projection_delta < -1.0
            THEN 1
            ELSE 0
        END as is_decline_trajectory

    FROM player_data
),

-- Platoon analysis
platoon_analysis AS (
    SELECT
        *,

        -- Is player platooned?
        CASE
            WHEN platoon IS NOT NULL AND platoon != '' THEN 1
            ELSE 0
        END as is_platooned,

        -- Platoon type
        CASE
            WHEN platoon LIKE '%vs L%' THEN 'vs_lhp_only'
            WHEN platoon LIKE '%vs R%' THEN 'vs_rhp_only'
            WHEN platoon IS NOT NULL AND platoon != '' THEN 'other'
            ELSE 'full_time'
        END as platoon_type,

        -- Platoon penalty: reduce projected value
        -- Platoon players typically get ~50-60% playing time
        CASE
            WHEN platoon IS NOT NULL AND platoon != '' THEN 0.55
            ELSE 1.0
        END as platoon_playing_time_factor,

        -- Adjusted WAR for platoon usage
        CASE
            WHEN platoon IS NOT NULL AND platoon != '' THEN proj_war * 0.55
            ELSE proj_war
        END as platoon_adjusted_war

    FROM trajectory_analysis
),

-- Injury risk analysis
injury_analysis AS (
    SELECT
        *,

        -- Current injury status
        is_injured,

        -- Injury severity classification (based on common keywords)
        CASE
            WHEN is_injured = 0 THEN 'healthy'
            WHEN injury_notes LIKE '%60-day IL%' THEN 'severe'
            WHEN injury_notes LIKE '%10-day IL%' THEN 'moderate'
            WHEN injury_notes LIKE '%day-to-day%' THEN 'minor'
            WHEN is_injured = 1 THEN 'unknown'
            ELSE 'healthy'
        END as injury_severity,

        -- Injury type flags (common injury types)
        CASE WHEN injury_notes LIKE '%Tommy John%' OR injury_notes LIKE '%UCL%' THEN 1 ELSE 0 END as has_tj_surgery,
        CASE WHEN injury_notes LIKE '%shoulder%' THEN 1 ELSE 0 END as has_shoulder_injury,
        CASE WHEN injury_notes LIKE '%hamstring%' THEN 1 ELSE 0 END as has_hamstring_injury,
        CASE WHEN injury_notes LIKE '%concussion%' THEN 1 ELSE 0 END as has_concussion,
        CASE WHEN injury_notes LIKE '%back%' THEN 1 ELSE 0 END as has_back_injury,

        -- Injury risk score (0-100, higher = more risk)
        CASE
            WHEN is_injured = 0 THEN 10  -- Baseline risk
            WHEN injury_notes LIKE '%60-day IL%' THEN 80
            WHEN injury_notes LIKE '%10-day IL%' THEN 50
            WHEN injury_notes LIKE '%day-to-day%' THEN 30
            WHEN is_injured = 1 THEN 40  -- Unknown severity
            ELSE 10
        END as injury_risk_score,

        -- Injury-adjusted WAR (discount for current injuries)
        CASE
            WHEN is_injured = 0 THEN proj_war
            WHEN injury_notes LIKE '%60-day IL%' THEN proj_war * 0.6  -- 40% discount
            WHEN injury_notes LIKE '%10-day IL%' THEN proj_war * 0.85 -- 15% discount
            WHEN injury_notes LIKE '%day-to-day%' THEN proj_war * 0.95 -- 5% discount
            WHEN is_injured = 1 THEN proj_war * 0.80  -- 20% discount for unknown
            ELSE proj_war
        END as injury_adjusted_war

    FROM platoon_analysis
),

-- Calculate composite adjustments
final_adjustments AS (
    SELECT
        *,

        -- Combined playing time factor (platoon × injury)
        platoon_playing_time_factor *
        CASE
            WHEN is_injured = 0 THEN 1.0
            WHEN injury_severity = 'severe' THEN 0.7
            WHEN injury_severity = 'moderate' THEN 0.9
            WHEN injury_severity = 'minor' THEN 0.98
            ELSE 0.85
        END as combined_playing_time_factor,

        -- Fully adjusted WAR (trajectory + platoon + injury)
        proj_war *
        platoon_playing_time_factor *
        CASE
            WHEN is_injured = 0 THEN 1.0
            WHEN injury_severity = 'severe' THEN 0.6
            WHEN injury_severity = 'moderate' THEN 0.85
            WHEN injury_severity = 'minor' THEN 0.95
            ELSE 0.80
        END as fully_adjusted_war,

        -- Risk flags
        CASE
            WHEN is_platooned = 1 OR injury_risk_score > 50 THEN 1
            ELSE 0
        END as has_elevated_risk,

        -- Opportunity flags
        CASE
            WHEN is_breakout_trajectory = 1 AND is_platooned = 0 AND is_injured = 0 THEN 1
            ELSE 0
        END as is_low_risk_breakout

    FROM injury_analysis
)

SELECT
    -- Identifiers
    playerid,
    mlbamid,
    player_name,
    teamid,
    team_code,
    depth_chart_position,
    depth_chart_role,
    age,
    bats,

    -- Development Trajectory
    age_phase,
    trajectory_class,
    development_score,
    age_adjusted_trajectory,
    is_breakout_trajectory,
    is_decline_trajectory,
    war_projection_delta,
    wrc_plus_projection_delta,

    -- Platoon Analysis
    is_platooned,
    platoon_type,
    platoon_playing_time_factor,
    platoon_adjusted_war,

    -- Injury Analysis
    is_injured,
    injury_severity,
    injury_risk_score,
    injury_adjusted_war,
    has_tj_surgery,
    has_shoulder_injury,
    has_hamstring_injury,
    has_concussion,
    has_back_injury,

    -- Combined Adjustments
    combined_playing_time_factor,
    fully_adjusted_war,

    -- Risk and Opportunity Flags
    has_elevated_risk,
    is_low_risk_breakout,

    -- Base Performance
    proj_war,
    proj_wrc_plus,
    actual_war,
    actual_wrc_plus,

    -- Metadata
    season

FROM final_adjustments

ORDER BY fully_adjusted_war DESC
