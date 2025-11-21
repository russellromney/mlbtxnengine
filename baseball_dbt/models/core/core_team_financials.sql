-- Team-level financial snapshot and constraints
--
-- This model calculates:
-- - Committed payroll by year (guaranteed contracts)
-- - Arbitration cost estimates
-- - Pre-arb cost estimates (league minimum)
-- - Total projected payroll
-- - Luxury tax payroll (uses AAV)
-- - Available spending capacity
-- - Distance to luxury tax threshold

{{ config(
    materialized='table'
) }}

WITH committed_contracts AS (
    -- Sum of all guaranteed contracts by team/year
    SELECT
        team_code,
        SUM(CASE WHEN salary_2026 IS NOT NULL THEN salary_2026 ELSE 0 END) as committed_2026,
        SUM(CASE
            WHEN end_season >= 2027 AND years_remaining >= 1
            THEN salary_2026  -- Approximate 2027 from 2026 salary if still under contract
            ELSE 0
        END) as committed_2027,
        SUM(CASE
            WHEN end_season >= 2028 AND years_remaining >= 2
            THEN salary_2026  -- Approximate 2028 from 2026 salary if still under contract
            ELSE 0
        END) as committed_2028
    FROM {{ ref('stg_contracts') }}
    WHERE is_guaranteed_contract = 1
    GROUP BY team_code
),

arb_estimates AS (
    -- Projected arbitration costs
    -- Using actual salary_2026 for arb players
    SELECT
        team_code,
        SUM(CASE WHEN salary_2026 IS NOT NULL THEN salary_2026 ELSE 0 END) as arb_2026,
        -- Assume 20% raise for 2027 (typical arb escalation)
        SUM(CASE
            WHEN salary_2026 IS NOT NULL THEN salary_2026 * 1.20
            ELSE 0
        END) as arb_2027
    FROM {{ ref('stg_contracts') }}
    WHERE is_arbitration = 1
    GROUP BY team_code
),

pre_arb_estimates AS (
    -- Pre-arb players cost league minimum (~$800k in 2026)
    SELECT
        team_code,
        COUNT(*) * 800000 as pre_arb_2026
    FROM {{ ref('stg_contracts') }}
    WHERE is_pre_arb = 1
    GROUP BY team_code
),

team_market_tiers AS (
    -- Classify teams by market size / spending capacity
    SELECT
        team_code,
        CASE
            WHEN team_code IN ('NYY', 'NYM', 'LAD', 'BOS', 'CHC', 'SFG') THEN 300000000  -- Big market
            WHEN team_code IN ('TB', 'OAK', 'CLE', 'MIL', 'PIT') THEN 100000000  -- Small market
            ELSE 180000000  -- Medium market
        END as estimated_spending_capacity
    FROM (
        SELECT DISTINCT team_code FROM {{ ref('stg_contracts') }}
    )
),

luxury_tax_calc AS (
    -- Luxury tax calculation uses AAV, not annual salary
    SELECT
        team_code,
        SUM(CASE
            WHEN is_pre_arb = 1 THEN 800000  -- Pre-arb at league minimum
            WHEN aav IS NOT NULL THEN aav
            WHEN salary_2026 IS NOT NULL THEN salary_2026  -- Fallback to annual salary
            ELSE 800000
        END) as luxury_tax_payroll
    FROM {{ ref('stg_contracts') }}
    GROUP BY team_code
)

SELECT
    team_market_tiers.team_code,

    -- 2026 Payroll
    COALESCE(committed_contracts.committed_2026, 0) +
    COALESCE(arb_estimates.arb_2026, 0) +
    COALESCE(pre_arb_estimates.pre_arb_2026, 0) as projected_payroll_2026,

    -- Breakdown
    COALESCE(committed_contracts.committed_2026, 0) as committed_2026,
    COALESCE(arb_estimates.arb_2026, 0) as arb_2026,
    COALESCE(pre_arb_estimates.pre_arb_2026, 0) as pre_arb_2026,

    -- 2027 Commitments
    COALESCE(committed_contracts.committed_2027, 0) +
    COALESCE(arb_estimates.arb_2027, 0) as projected_payroll_2027,

    -- 2028 Commitments
    COALESCE(committed_contracts.committed_2028, 0) as projected_payroll_2028,

    -- Luxury Tax Calculation (uses AAV)
    COALESCE(luxury_tax_calc.luxury_tax_payroll, 0) as luxury_tax_payroll,

    -- Capacity estimates
    team_market_tiers.estimated_spending_capacity,

    -- Available space
    team_market_tiers.estimated_spending_capacity - (
        COALESCE(committed_contracts.committed_2026, 0) +
        COALESCE(arb_estimates.arb_2026, 0) +
        COALESCE(pre_arb_estimates.pre_arb_2026, 0)
    ) as available_2026,

    -- Luxury tax proximity (2026 CBT threshold is ~$241M)
    241000000 - COALESCE(luxury_tax_calc.luxury_tax_payroll, 0) as distance_to_tax_threshold,

    -- Financial flexibility classification
    CASE
        WHEN (team_market_tiers.estimated_spending_capacity - (
            COALESCE(committed_contracts.committed_2026, 0) +
            COALESCE(arb_estimates.arb_2026, 0) +
            COALESCE(pre_arb_estimates.pre_arb_2026, 0)
        )) > 50000000 AND (241000000 - COALESCE(luxury_tax_calc.luxury_tax_payroll, 0)) > 30000000
        THEN 'high_capacity'

        WHEN (team_market_tiers.estimated_spending_capacity - (
            COALESCE(committed_contracts.committed_2026, 0) +
            COALESCE(arb_estimates.arb_2026, 0) +
            COALESCE(pre_arb_estimates.pre_arb_2026, 0)
        )) > 20000000
        THEN 'moderate_capacity'

        WHEN (team_market_tiers.estimated_spending_capacity - (
            COALESCE(committed_contracts.committed_2026, 0) +
            COALESCE(arb_estimates.arb_2026, 0) +
            COALESCE(pre_arb_estimates.pre_arb_2026, 0)
        )) > 0
        THEN 'limited_capacity'

        ELSE 'no_capacity'
    END as financial_flexibility

FROM team_market_tiers
LEFT JOIN committed_contracts USING (team_code)
LEFT JOIN arb_estimates USING (team_code)
LEFT JOIN pre_arb_estimates USING (team_code)
LEFT JOIN luxury_tax_calc USING (team_code)
ORDER BY projected_payroll_2026 DESC
