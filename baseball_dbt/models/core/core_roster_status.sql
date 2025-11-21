-- Roster status and contract control analysis
--
-- Calculates service time milestones, arbitration/FA timelines, and 40-man roster status
-- Critical for understanding contract control and roster flexibility

{{ config(materialized='table') }}

WITH roster_data AS (
    SELECT
        playerid,
        mlbamid,
        player_name,
        teamid,
        team_code,
        depth_chart_position,
        depth_chart_role,

        -- Roster status
        is_on_40man,
        option_years_remaining,
        service_time_years,
        acquisition_method,

        -- Performance
        proj_war,
        age,

        -- Metadata
        season

    FROM {{ ref('stg_fg_rosters') }}
),

contract_control AS (
    SELECT
        *,

        -- MLB service time milestones
        -- 0-3 years: Pre-arbitration (team control, near league minimum)
        -- 3-6 years: Arbitration eligible (team control, arbitration salary)
        -- 6+ years: Free agent eligible

        CASE
            WHEN service_time_years < 3.0 THEN 'pre_arb'
            WHEN service_time_years < 6.0 THEN 'arb_eligible'
            ELSE 'fa_eligible'
        END as contract_status,

        -- Years of team control remaining
        CASE
            WHEN service_time_years < 6.0 THEN 6.0 - service_time_years
            ELSE 0.0
        END as years_of_control_remaining,

        -- Years to free agency
        CASE
            WHEN service_time_years < 6.0 THEN CAST(CEIL(6.0 - service_time_years) AS INTEGER)
            ELSE 0
        END as years_to_free_agency,

        -- Years to arbitration (if not yet eligible)
        CASE
            WHEN service_time_years < 3.0 THEN CAST(CEIL(3.0 - service_time_years) AS INTEGER)
            ELSE 0
        END as years_to_arb_eligibility,

        -- Which arbitration year (arb1, arb2, arb3)
        CASE
            WHEN service_time_years >= 3.0 AND service_time_years < 4.0 THEN 1
            WHEN service_time_years >= 4.0 AND service_time_years < 5.0 THEN 2
            WHEN service_time_years >= 5.0 AND service_time_years < 6.0 THEN 3
            ELSE NULL
        END as arb_year,

        -- Super-two eligible (top 22% of 2-3 year service time players get 4 arb years)
        -- Simplified: assume players with 2.0-3.0 years might be super-two
        CASE
            WHEN service_time_years >= 2.0 AND service_time_years < 3.0 THEN 1
            ELSE 0
        END as potential_super_two,

        -- Contract control value tier
        CASE
            WHEN service_time_years < 3.0 AND proj_war >= 2.0 THEN 'elite_control'  -- Pre-arb, productive
            WHEN service_time_years < 6.0 AND proj_war >= 2.0 THEN 'strong_control' -- Arb, productive
            WHEN service_time_years < 6.0 AND proj_war < 2.0 THEN 'neutral_control' -- Arb, replacement level
            ELSE 'low_control'  -- FA eligible or low value
        END as control_value_tier

    FROM roster_data
),

roster_mechanics AS (
    SELECT
        *,

        -- 40-man roster value/risk flags

        -- DFA risk: On 40-man, no options, low projected value
        CASE
            WHEN is_on_40man = 1
             AND option_years_remaining = 0
             AND proj_war < 1.0
            THEN 1
            ELSE 0
        END as dfa_risk,

        -- Roster flexibility: On 40-man with options remaining
        CASE
            WHEN is_on_40man = 1
             AND option_years_remaining > 0
            THEN 1
            ELSE 0
        END as has_roster_flexibility,

        -- Rule 5 eligible: Not on 40-man, low service time, valuable
        -- (Simplified: actual Rule 5 rules are complex based on signing age)
        CASE
            WHEN is_on_40man = 0
             AND service_time_years < 1.0
             AND proj_war >= 1.5
            THEN 1
            ELSE 0
        END as rule_5_exposure,

        -- Options exhausted: On 40-man but can't freely shuttle to minors
        CASE
            WHEN is_on_40man = 1
             AND option_years_remaining = 0
            THEN 1
            ELSE 0
        END as options_exhausted,

        -- Young player on 40-man: High upside, roster flexibility
        CASE
            WHEN is_on_40man = 1
             AND age < 26
             AND option_years_remaining >= 2
             AND proj_war >= 1.0
            THEN 1
            ELSE 0
        END as valuable_40man_asset

    FROM contract_control
),

-- Calculate contract control premium
control_premium AS (
    SELECT
        *,

        -- Years of control is valuable - each year of pre-FA control adds value
        -- Use exponential decay: early years more valuable than later years
        CASE
            WHEN years_of_control_remaining > 0 THEN
                -- Base value: $2M per year of control, with decay
                (years_of_control_remaining * 2.0) *
                (1.0 + (6.0 - service_time_years) / 6.0)  -- More valuable for younger service time
            ELSE 0.0
        END as control_premium_millions,

        -- Pre-arb premium: Players making near league minimum are extra valuable
        CASE
            WHEN contract_status = 'pre_arb' AND proj_war >= 2.0 THEN
                -- Expected salary savings vs market rate
                proj_war * 8.0 - 1.0  -- $8M/WAR market rate - ~$1M pre-arb salary
            ELSE 0.0
        END as pre_arb_surplus_millions

    FROM roster_mechanics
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

    -- Basic roster status
    is_on_40man,
    option_years_remaining,
    service_time_years,
    acquisition_method,

    -- Contract control
    contract_status,
    years_of_control_remaining,
    years_to_free_agency,
    years_to_arb_eligibility,
    arb_year,
    potential_super_two,
    control_value_tier,

    -- Roster mechanics flags
    dfa_risk,
    has_roster_flexibility,
    rule_5_exposure,
    options_exhausted,
    valuable_40man_asset,

    -- Financial value
    control_premium_millions,
    pre_arb_surplus_millions,

    -- Performance context
    proj_war,
    age,

    -- Metadata
    season

FROM control_premium

ORDER BY control_premium_millions DESC
