-- Staging model for player contracts
--
-- Source: data/raw/contracts/contracts_2026.json
--
-- This model loads actual contract data from FanGraphs/Spotrac
-- and provides the foundation for payroll/salary analysis.
--
-- Note: This only includes ~636 players with documented contracts.
-- Missing players (league minimum, some pre-arb) need to be filled
-- in downstream models using service time estimation.

{{ config(
    materialized='table'
) }}

SELECT
    playerid,
    mlbamid,
    player_name,
    team_code,
    season,
    contract_type,
    years_total,
    contract_total,
    aav,
    start_season,
    end_season,
    salary_2026,
    salary_type,
    has_club_option,
    has_player_option,
    has_vesting_option,
    is_free_agent,
    age,
    service_time as service_time_years,

    -- Calculate years remaining (from 2026 perspective)
    end_season - 2026 as years_remaining,

    -- Classify contract status for downstream use
    CASE
        WHEN contract_type = 'Pre-Arbitration' THEN 'pre_arb'
        WHEN contract_type IN ('Arbitration', 'Free Agent/Arb') THEN
            CASE
                WHEN service_time < 3.0 THEN 'arb_1'
                WHEN service_time < 4.0 THEN 'arb_2'
                WHEN service_time < 5.0 THEN 'arb_3'
                ELSE 'arb_3'  -- Edge case
            END
        WHEN contract_type IN ('Free Agent', 'Extension') THEN 'guaranteed'
        ELSE 'other'
    END as contract_status_clean,

    -- Flags for filtering
    CASE WHEN contract_type IN ('Free Agent', 'Extension') THEN 1 ELSE 0 END as is_guaranteed_contract,
    CASE WHEN contract_type IN ('Arbitration', 'Free Agent/Arb') THEN 1 ELSE 0 END as is_arbitration,
    CASE WHEN contract_type = 'Pre-Arbitration' THEN 1 ELSE 0 END as is_pre_arb

FROM raw_contracts
ORDER BY team_code, salary_2026 DESC
