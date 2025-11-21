-- Team-level 40-man roster tracking and constraints
--
-- Aggregates individual player roster status into team-level constraints
-- to evaluate roster flexibility and transaction capacity.
--
-- Based on core_roster_status player-level data

{{ config(
    materialized='table'
) }}

SELECT
    team_code,

    -- Current 40-man count
    SUM(CASE WHEN is_on_40man = 1 THEN 1 ELSE 0 END) as current_40man_count,
    40 - SUM(CASE WHEN is_on_40man = 1 THEN 1 ELSE 0 END) as available_40man_spots,

    -- Options situation
    SUM(CASE WHEN is_on_40man = 1 AND option_years_remaining = 0 THEN 1 ELSE 0 END) as players_out_of_options,
    SUM(CASE WHEN is_on_40man = 1 AND option_years_remaining > 0 THEN 1 ELSE 0 END) as players_with_options,

    -- Rule 5 protection needs
    SUM(CASE WHEN rule_5_exposure = 1 THEN 1 ELSE 0 END) as prospects_need_protection,

    -- DFA candidates (out of options, negative/low value)
    SUM(CASE WHEN dfa_risk = 1 THEN 1 ELSE 0 END) as dfa_candidates,

    -- Valuable 40-man assets
    SUM(CASE WHEN valuable_40man_asset = 1 THEN 1 ELSE 0 END) as valuable_40man_assets,

    -- Roster flexibility score (players with options and flexibility)
    SUM(CASE WHEN has_roster_flexibility = 1 THEN 1 ELSE 0 END) as players_with_flexibility,

    -- Roster crunch score (0-100, higher = more constrained)
    -- Formula: fewer spots + more rule 5 needs + more out of options = higher crunch
    CAST(
        100 - (40 - SUM(CASE WHEN is_on_40man = 1 THEN 1 ELSE 0 END)) * 10 +  -- Fewer spots = higher score
        SUM(CASE WHEN rule_5_exposure = 1 THEN 1 ELSE 0 END) * 5 +              -- More rule 5 needs = higher
        SUM(CASE WHEN is_on_40man = 1 AND option_years_remaining = 0 THEN 1 ELSE 0 END) * 3  -- More out of options = higher
    AS INTEGER) as roster_crunch_score,

    -- Roster flexibility classification
    CASE
        WHEN (40 - SUM(CASE WHEN is_on_40man = 1 THEN 1 ELSE 0 END)) >= 3
         AND (100 - (40 - SUM(CASE WHEN is_on_40man = 1 THEN 1 ELSE 0 END)) * 10 +
              SUM(CASE WHEN rule_5_exposure = 1 THEN 1 ELSE 0 END) * 5 +
              SUM(CASE WHEN is_on_40man = 1 AND option_years_remaining = 0 THEN 1 ELSE 0 END) * 3) < 30
        THEN 'flexible'

        WHEN (40 - SUM(CASE WHEN is_on_40man = 1 THEN 1 ELSE 0 END)) >= 1
         AND (100 - (40 - SUM(CASE WHEN is_on_40man = 1 THEN 1 ELSE 0 END)) * 10 +
              SUM(CASE WHEN rule_5_exposure = 1 THEN 1 ELSE 0 END) * 5 +
              SUM(CASE WHEN is_on_40man = 1 AND option_years_remaining = 0 THEN 1 ELSE 0 END) * 3) < 60
        THEN 'tight'

        ELSE 'constrained'
    END as roster_flexibility,

    -- Contract control breakdown
    SUM(CASE WHEN contract_status = 'pre_arb' THEN 1 ELSE 0 END) as players_pre_arb,
    SUM(CASE WHEN contract_status = 'arb_eligible' THEN 1 ELSE 0 END) as players_arb_eligible,
    SUM(CASE WHEN contract_status = 'fa_eligible' THEN 1 ELSE 0 END) as players_fa_eligible,

    -- Control value
    SUM(CASE WHEN control_value_tier = 'elite_control' THEN 1 ELSE 0 END) as players_elite_control,
    SUM(CASE WHEN control_value_tier = 'strong_control' THEN 1 ELSE 0 END) as players_strong_control,

    -- Total control premium value on roster (millions)
    SUM(control_premium_millions) as total_control_premium_millions,
    SUM(pre_arb_surplus_millions) as total_pre_arb_surplus_millions

FROM {{ ref('core_roster_status') }}
GROUP BY team_code
ORDER BY roster_crunch_score DESC
