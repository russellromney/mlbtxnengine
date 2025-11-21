-- Team-context adjusted player valuations
--
-- Combines all valuation components with team-specific context to calculate
-- what each player is worth TO A SPECIFIC TEAM.
--
-- Universal Value Components (same for all teams):
-- - Base surplus value (WAR × $8M - Salary)
-- - Position flexibility bonus
-- - Prospect upside bonus
-- - Roster flexibility (option years)
-- - Contract control premium
--
-- Team-Specific Context (varies by team):
-- - Depth multiplier (does player address a weakness?)
-- - Window multiplier (does player fit team's timeline?)
-- - Risk adjustment (platoon, injury, trajectory)

{{ config(materialized='table') }}

WITH base_values AS (
    -- Start with existing enhanced trade values
    SELECT
        player_id AS playerid,
        player_name,
        team AS current_team,
        position AS primary_position,

        -- Base components
        war AS projected_war,
        COALESCE(salary_2026, aav) AS current_salary,
        surplus_value AS base_surplus_value,

        -- Enhancement bonuses
        position_flex_bonus AS positional_flexibility_bonus,
        prospect_upside_bonus,

        -- Total universal value
        adjusted_surplus_value,
        adjusted_trade_value_tier AS tier

    FROM {{ ref('mart_trade_values_enhanced_v2') }}
),

-- Add new valuation components
enhanced_components AS (
    SELECT
        b.*,

        -- Roster status
        rs.years_of_control_remaining,
        rs.contract_status,
        rs.control_premium_millions,
        rs.pre_arb_surplus_millions,

        -- Option years value
        ov.roster_flexibility_premium_millions,
        ov.option_years_remaining,

        -- Trajectory adjustments
        pt.fully_adjusted_war,
        pt.is_platooned,
        pt.platoon_playing_time_factor,
        pt.injury_risk_score,
        pt.is_breakout_trajectory,
        pt.is_decline_trajectory,

        -- Contact quality insights
        cq.is_buy_low_candidate,
        cq.is_sell_high_candidate,
        cq.buy_low_upside_war,
        cq.sell_high_risk_war

    FROM base_values b
    LEFT JOIN {{ ref('core_roster_status') }} rs
        ON b.playerid = rs.playerid
    LEFT JOIN {{ ref('core_option_years_value') }} ov
        ON b.playerid = ov.playerid
    LEFT JOIN {{ ref('core_player_trajectory') }} pt
        ON b.playerid = pt.playerid
    LEFT JOIN {{ ref('core_contact_quality') }} cq
        ON b.playerid = cq.playerid
),

-- Calculate enhanced universal value
enhanced_universal AS (
    SELECT
        *,

        -- Enhanced Universal Value (applies to all teams equally)
        adjusted_surplus_value +
        COALESCE(roster_flexibility_premium_millions, 0) +
        COALESCE(control_premium_millions, 0) +
        COALESCE(buy_low_upside_war * 8.0, 0)  -- Convert WAR to dollars
        as enhanced_universal_value

    FROM enhanced_components
),

-- Cross-join with all teams to create team-specific valuations
team_player_combinations AS (
    SELECT
        tw.teamid,
        tw.team_code as target_team,
        tw.window_status,
        tw.immediate_war_multiplier,
        tw.prospect_value_multiplier,
        tw.control_value_multiplier,

        p.*

    FROM {{ ref('mart_team_competitive_windows') }} tw
    CROSS JOIN enhanced_universal p
),

-- Get team depth chart context for each position
depth_context AS (
    SELECT
        teamid,
        team_code,
        depth_chart_position,

        is_position_weakness,
        has_strong_depth,
        starter_war,
        backup_war,
        depth_quality_score

    FROM {{ ref('core_depth_charts') }}
    WHERE is_starter = 1  -- One row per team/position
),

-- Join depth context
with_depth AS (
    SELECT
        tpc.*,

        dc.is_position_weakness,
        dc.has_strong_depth,
        dc.starter_war as position_starter_war,
        dc.backup_war as position_backup_war,
        dc.depth_quality_score as position_depth_score

    FROM team_player_combinations tpc
    LEFT JOIN depth_context dc
        ON tpc.teamid = dc.teamid
        AND tpc.primary_position = dc.depth_chart_position
),

-- Calculate team-specific multipliers
context_multipliers AS (
    SELECT
        *,

        -- DEPTH MULTIPLIER: Does player address a need?
        CASE
            -- High premium: Addresses a clear weakness
            WHEN is_position_weakness = 1
             AND projected_war > COALESCE(position_starter_war, 0)
            THEN 1.3

            -- Moderate premium: Upgrade at weak position
            WHEN is_position_weakness = 1
             AND projected_war > COALESCE(position_starter_war, 0) * 0.8
            THEN 1.15

            -- Slight premium: Marginal upgrade
            WHEN projected_war > COALESCE(position_starter_war, 0)
            THEN 1.05

            -- Discount: Redundant depth
            WHEN has_strong_depth = 1
             AND projected_war < COALESCE(position_starter_war, 0)
            THEN 0.7

            -- Neutral
            ELSE 1.0
        END as depth_multiplier,

        -- WINDOW MULTIPLIER: Does player fit team's timeline?
        CASE window_status
            -- Win-now teams: premium on proven vets, discount prospects
            WHEN 'win_now' THEN
                CASE
                    WHEN years_of_control_remaining > 0 AND projected_war >= 3.0 THEN 1.2  -- Star with control
                    WHEN contract_status = 'pre_arb' THEN 0.7  -- Too young/unproven
                    ELSE immediate_war_multiplier
                END

            -- Rebuilding teams: premium on prospects/control, discount vets
            WHEN 'rebuilding' THEN
                CASE
                    WHEN years_of_control_remaining >= 4 THEN 1.4  -- Long control
                    WHEN years_of_control_remaining < 2 THEN 0.4   -- Expiring soon
                    ELSE prospect_value_multiplier
                END

            -- Opening window: premium on young controllable players
            WHEN 'opening' THEN
                CASE
                    WHEN years_of_control_remaining >= 3 AND projected_war >= 2.0 THEN 1.25
                    WHEN years_of_control_remaining < 2 THEN 0.85
                    ELSE 1.0
                END

            -- Competing: balanced approach
            ELSE 1.0
        END as window_multiplier,

        -- RISK MULTIPLIER: Adjust for platoon, injury, trajectory
        1.0 *
        COALESCE(platoon_playing_time_factor, 1.0) *  -- Platoon discount
        CASE
            WHEN injury_risk_score > 70 THEN 0.7  -- High injury risk
            WHEN injury_risk_score > 50 THEN 0.85  -- Moderate injury risk
            WHEN injury_risk_score > 30 THEN 0.95  -- Low injury risk
            ELSE 1.0
        END *
        CASE
            WHEN is_decline_trajectory = 1 THEN 0.9  -- Declining player
            WHEN is_breakout_trajectory = 1 THEN 1.1  -- Breakout candidate
            ELSE 1.0
        END
        as risk_multiplier,

        -- BUY-LOW BONUS: Additional value if undervalued
        CASE
            WHEN is_buy_low_candidate = 1 THEN 1.15
            WHEN is_sell_high_candidate = 1 THEN 0.85
            ELSE 1.0
        END as market_efficiency_multiplier

    FROM with_depth
),

-- Calculate final team-specific values
team_specific_values AS (
    SELECT
        *,

        -- Combined multiplier
        depth_multiplier *
        window_multiplier *
        risk_multiplier *
        market_efficiency_multiplier
        as combined_multiplier,

        -- Team-specific surplus value
        enhanced_universal_value *
        depth_multiplier *
        window_multiplier *
        risk_multiplier *
        market_efficiency_multiplier
        as team_specific_surplus_value,

        -- Net impact: value added over current option
        CASE
            WHEN COALESCE(position_starter_war, 0) > 0 THEN
                (fully_adjusted_war - COALESCE(position_starter_war, 0)) * 8.0
            ELSE
                fully_adjusted_war * 8.0
        END as net_roster_impact_millions

    FROM context_multipliers
),

-- Classify team-specific value tiers
final_tiers AS (
    SELECT
        *,

        -- Team-specific value tier
        CASE
            WHEN team_specific_surplus_value >= 40 THEN 'elite_fit'
            WHEN team_specific_surplus_value >= 25 THEN 'strong_fit'
            WHEN team_specific_surplus_value >= 15 THEN 'good_fit'
            WHEN team_specific_surplus_value >= 5 THEN 'moderate_fit'
            WHEN team_specific_surplus_value >= 0 THEN 'marginal_fit'
            ELSE 'poor_fit'
        END as team_fit_tier,

        -- Is this player a match for this team?
        CASE
            WHEN combined_multiplier >= 1.2 THEN 'strong_match'
            WHEN combined_multiplier >= 1.0 THEN 'match'
            WHEN combined_multiplier >= 0.8 THEN 'weak_match'
            ELSE 'mismatch'
        END as fit_classification,

        -- Acquisition priority
        CASE
            WHEN is_position_weakness = 1
             AND team_specific_surplus_value >= 15
             AND window_multiplier >= 1.0
            THEN 'high_priority'

            WHEN team_specific_surplus_value >= 20
             AND combined_multiplier >= 1.1
            THEN 'medium_priority'

            WHEN team_specific_surplus_value >= 10
            THEN 'low_priority'

            ELSE 'not_recommended'
        END as acquisition_priority

    FROM team_specific_values
)

SELECT
    -- Team context
    target_team,
    window_status,

    -- Player identification
    playerid,
    player_name,
    current_team,
    primary_position,

    -- Universal value components
    projected_war,
    fully_adjusted_war,
    base_surplus_value,
    enhanced_universal_value,

    -- Team-specific multipliers
    depth_multiplier,
    window_multiplier,
    risk_multiplier,
    market_efficiency_multiplier,
    combined_multiplier,

    -- Team-specific value
    team_specific_surplus_value,
    net_roster_impact_millions,

    -- Classifications
    team_fit_tier,
    fit_classification,
    acquisition_priority,

    -- Context flags
    is_position_weakness,
    has_strong_depth,
    is_buy_low_candidate,
    is_sell_high_candidate,
    is_breakout_trajectory,
    is_decline_trajectory,

    -- Roster mechanics
    years_of_control_remaining,
    option_years_remaining,
    contract_status,

    -- Position context
    position_starter_war,
    position_depth_score

FROM final_tiers

-- Don't show player to their current team (can't trade for yourself)
WHERE target_team != current_team

ORDER BY target_team, team_specific_surplus_value DESC
