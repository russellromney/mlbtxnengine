-- Service Time & Team Control (Tier 2 Factor #4)
--
-- Years of team control remaining - the most important factor in trade value
--
-- MLB service time rules:
-- - 0-3 years: Pre-arbitration (league minimum ~$750K)
-- - 3-6 years: Arbitration (escalating salaries)
-- - 6+ years: Free agency (unrestricted)
-- - Super Two: 2.0-3.0 years + top 22% = 4 arb years instead of 3
--
-- Why this matters:
-- - More control = higher trade value
-- - 6 years of control (rookie) = most valuable asset
-- - 1 year of control = rental, lower value
-- - Super Two threshold players = complexity risk
--
-- Value multipliers:
-- - 5-6 years remaining: 1.40× (elite control)
-- - 4 years remaining: 1.25× (excellent control)
-- - 3 years remaining: 1.10× (good control)
-- - 2 years remaining: 1.00× (moderate control)
-- - 1 year remaining: 0.85× (rental)
-- - Free agent: 0.70× (no control, just production)

{{ config(materialized='table') }}

WITH latest_contracts AS (
    SELECT
        playerid,
        player_name,
        age,
        service_time,
        contract_type,
        season,
        ROW_NUMBER() OVER (PARTITION BY playerid ORDER BY season DESC) as recency_rank
    FROM raw_contracts
    WHERE service_time IS NOT NULL
),

current_service_time AS (
    SELECT
        playerid,
        player_name,
        age,
        service_time,
        contract_type
    FROM latest_contracts
    WHERE recency_rank = 1
)

SELECT
    playerid as player_id,
    player_name,
    age,
    service_time,
    contract_type,

    -- Years of control remaining (6.0 years = free agency)
    CASE
        WHEN service_time >= 6.0 THEN 0.0
        ELSE ROUND(6.0 - service_time, 1)
    END as years_control_remaining,

    -- Service time tier
    CASE
        WHEN service_time < 1.0 THEN 'rookie'
        WHEN service_time < 3.0 THEN 'pre_arbitration'
        WHEN service_time < 6.0 THEN 'arbitration'
        ELSE 'free_agent'
    END as service_tier,

    -- Super Two risk flag (2.0-2.5 years = heightened risk)
    CASE
        WHEN service_time BETWEEN 2.0 AND 2.5 THEN 1
        ELSE 0
    END as super_two_risk,

    -- Control tier (for display)
    CASE
        WHEN service_time >= 6.0 THEN 'no_control'
        WHEN 6.0 - service_time >= 5.0 THEN 'elite_control'
        WHEN 6.0 - service_time >= 4.0 THEN 'excellent_control'
        WHEN 6.0 - service_time >= 3.0 THEN 'good_control'
        WHEN 6.0 - service_time >= 2.0 THEN 'moderate_control'
        WHEN 6.0 - service_time >= 1.0 THEN 'rental'
        ELSE 'expiring'
    END as control_tier,

    -- Team control multiplier
    -- This multiplies the player's base value
    CASE
        -- Elite control (5-6 years): +40% value
        WHEN 6.0 - service_time >= 5.0 THEN 1.40

        -- Excellent control (4-5 years): +25% value
        WHEN 6.0 - service_time >= 4.0 THEN 1.25

        -- Good control (3-4 years): +10% value
        WHEN 6.0 - service_time >= 3.0 THEN 1.10

        -- Moderate control (2-3 years): neutral
        WHEN 6.0 - service_time >= 2.0 THEN 1.00

        -- Rental (1-2 years): -15% value (uncertainty)
        WHEN 6.0 - service_time >= 1.0 THEN 0.85

        -- Free agent/expiring: -30% value (no control premium)
        ELSE 0.70
    END as team_control_multiplier,

    -- Super Two penalty (small discount for players at risk)
    CASE
        WHEN service_time BETWEEN 2.0 AND 2.5 THEN 0.97  -- -3% for Super Two risk
        ELSE 1.00
    END as super_two_adjustment,

    -- Combined multiplier
    CASE
        -- Elite control with no Super Two risk
        WHEN 6.0 - service_time >= 5.0 THEN 1.40

        WHEN 6.0 - service_time >= 4.0 THEN 1.25

        WHEN 6.0 - service_time >= 3.0 THEN 1.10

        -- Moderate control - check Super Two risk
        WHEN 6.0 - service_time >= 2.0 THEN
            CASE WHEN service_time BETWEEN 2.0 AND 2.5 THEN 0.97 ELSE 1.00 END

        WHEN 6.0 - service_time >= 1.0 THEN 0.85

        ELSE 0.70
    END as final_control_multiplier,

    -- Estimated cost control advantage (compared to free agent value)
    -- Players with more control cost less per WAR
    CASE
        WHEN service_time < 1.0 THEN 'maximum'  -- League minimum
        WHEN service_time < 3.0 THEN 'high'     -- Pre-arb
        WHEN service_time < 4.0 THEN 'moderate' -- Early arb
        WHEN service_time < 6.0 THEN 'low'      -- Late arb
        ELSE 'none'                              -- Free agent
    END as cost_control_tier

FROM current_service_time
ORDER BY years_control_remaining DESC, service_time ASC
