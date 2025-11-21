-- Option years value and roster flexibility analysis
--
-- Calculates the roster flexibility premium from having option years remaining.
-- Players with options can be freely moved between MLB and minors, providing
-- valuable roster management flexibility.

{{ config(materialized='table') }}

WITH option_data AS (
    SELECT
        playerid,
        mlbamid,
        player_name,
        teamid,
        team_code,
        depth_chart_position,
        depth_chart_role,
        age,

        -- Roster status
        is_on_40man,
        option_years_remaining,
        service_time_years,

        -- Performance
        proj_war,

        season

    FROM {{ ref('stg_fg_rosters') }}
),

-- Calculate option years value
option_value AS (
    SELECT
        *,

        -- Option status classification
        CASE
            WHEN option_years_remaining >= 3 THEN 'full_options'     -- Maximum flexibility
            WHEN option_years_remaining = 2 THEN 'good_options'      -- Strong flexibility
            WHEN option_years_remaining = 1 THEN 'limited_options'   -- Some flexibility
            ELSE 'no_options'                                         -- No flexibility
        END as option_status,

        -- Options exhausted flag (on 40-man, no options)
        CASE
            WHEN is_on_40man = 1 AND option_years_remaining = 0 THEN 1
            ELSE 0
        END as options_exhausted,

        -- Roster flexibility score (0-100)
        -- Based on options remaining and player value
        CASE
            WHEN is_on_40man = 0 THEN 0  -- Not on 40-man, options don't matter yet
            WHEN option_years_remaining = 0 THEN 10  -- No flexibility
            WHEN option_years_remaining = 1 THEN 40  -- Limited flexibility
            WHEN option_years_remaining = 2 THEN 70  -- Good flexibility
            ELSE 100  -- Full flexibility
        END as roster_flexibility_score,

        -- Value tier: combines options with player quality
        CASE
            -- High value: Good player + full options
            WHEN option_years_remaining >= 2
             AND proj_war >= 2.0
             AND age < 28
            THEN 'elite_flexibility'

            -- Good value: Good player + some options OR decent player + full options
            WHEN (option_years_remaining >= 1 AND proj_war >= 2.0)
              OR (option_years_remaining >= 2 AND proj_war >= 1.0)
            THEN 'strong_flexibility'

            -- Neutral: Average player with options
            WHEN option_years_remaining >= 1
             AND proj_war >= 0.5
            THEN 'moderate_flexibility'

            -- Low value: No options or low quality
            ELSE 'limited_flexibility'
        END as flexibility_value_tier

    FROM option_data
),

-- Calculate financial value of roster flexibility
flexibility_premium AS (
    SELECT
        *,

        -- Dollar value of roster flexibility
        -- Each option year provides roster management value
        -- More valuable for productive players (can platoon, develop, manage innings)
        CASE
            WHEN is_on_40man = 0 THEN 0.0  -- Not on 40-man yet

            WHEN option_years_remaining = 0 THEN 0.0  -- No options

            WHEN option_years_remaining = 1 THEN
                -- 1 option year: ~$1-2M value depending on player quality
                CASE
                    WHEN proj_war >= 2.0 THEN 2.0
                    WHEN proj_war >= 1.0 THEN 1.5
                    ELSE 1.0
                END

            WHEN option_years_remaining = 2 THEN
                -- 2 option years: ~$2-4M value
                CASE
                    WHEN proj_war >= 2.0 THEN 4.0
                    WHEN proj_war >= 1.0 THEN 3.0
                    ELSE 2.0
                END

            ELSE  -- 3 option years
                -- 3 option years: ~$3-6M value (full flexibility)
                CASE
                    WHEN proj_war >= 2.0 THEN 6.0
                    WHEN proj_war >= 1.0 THEN 4.5
                    ELSE 3.0
                END
        END as roster_flexibility_premium_millions,

        -- WAR bonus from roster flexibility
        -- Convert dollar value to WAR equivalent ($8M per WAR)
        CASE
            WHEN is_on_40man = 1 AND option_years_remaining > 0 THEN
                -- Scale based on options and player quality
                (option_years_remaining * 0.3) *
                CASE
                    WHEN proj_war >= 2.0 THEN 1.0
                    WHEN proj_war >= 1.0 THEN 0.7
                    ELSE 0.4
                END
            ELSE 0.0
        END as roster_flexibility_war_bonus

    FROM option_value
),

-- Identify option-related opportunities and risks
option_scenarios AS (
    SELECT
        *,

        -- OPPORTUNITY: Young player with full options (can develop in minors)
        CASE
            WHEN option_years_remaining >= 2
             AND age < 26
             AND proj_war >= 1.0
             AND is_on_40man = 1
            THEN 1
            ELSE 0
        END as is_development_asset,

        -- OPPORTUNITY: Quality player with options (can platoon/rest)
        CASE
            WHEN option_years_remaining >= 1
             AND proj_war >= 2.0
             AND is_on_40man = 1
            THEN 1
            ELSE 0
        END as is_roster_management_asset,

        -- RISK: Out of options, below replacement level
        CASE
            WHEN option_years_remaining = 0
             AND proj_war < 0.5
             AND is_on_40man = 1
            THEN 1
            ELSE 0
        END as is_dfa_candidate,

        -- RISK: Last option year, unproven player
        CASE
            WHEN option_years_remaining = 1
             AND service_time_years < 2.0
             AND proj_war < 1.5
             AND is_on_40man = 1
            THEN 1
            ELSE 0
        END as is_option_crunch_risk,

        -- VALUE: Options + youth + performance = ideal trade chip
        CASE
            WHEN option_years_remaining >= 2
             AND age < 27
             AND proj_war >= 2.0
             AND is_on_40man = 1
            THEN 1
            ELSE 0
        END as is_premium_40man_asset

    FROM flexibility_premium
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

    -- Option Status
    is_on_40man,
    option_years_remaining,
    option_status,
    options_exhausted,

    -- Flexibility Scores
    roster_flexibility_score,
    flexibility_value_tier,

    -- Financial Value
    roster_flexibility_premium_millions,
    roster_flexibility_war_bonus,

    -- Opportunity and Risk Flags
    is_development_asset,
    is_roster_management_asset,
    is_dfa_candidate,
    is_option_crunch_risk,
    is_premium_40man_asset,

    -- Base Performance
    proj_war,
    service_time_years,

    -- Metadata
    season

FROM option_scenarios

ORDER BY roster_flexibility_premium_millions DESC
