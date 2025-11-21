-- Combined financial and roster constraints for trade evaluation
--
-- Combines:
-- - Financial capacity (core_team_financials)
-- - Roster capacity (core_40man_status)
-- - Competitive window (mart_team_competitive_windows)
--
-- Outputs team-level trade acquisition constraints

{{ config(materialized='table') }}

SELECT
    f.team_code,
    w.window_status,

    -- Financial capacity
    f.projected_payroll_2026,
    f.available_2026,
    f.distance_to_tax_threshold,

    CASE
        WHEN f.available_2026 > 50000000 AND f.distance_to_tax_threshold > 30000000 THEN 'high_capacity'
        WHEN f.available_2026 > 20000000 THEN 'moderate_capacity'
        WHEN f.available_2026 > 0 THEN 'limited_capacity'
        ELSE 'no_capacity'
    END as financial_flexibility,

    -- Roster capacity
    r.available_40man_spots,
    r.roster_crunch_score,
    r.roster_flexibility,

    -- Combined trade constraints
    CASE
        -- No financial or roster room
        WHEN (f.available_2026 <= 0 OR r.available_40man_spots = 0)
        THEN 'salary_dump_only'

        -- Rebuilding teams only add controllable players
        WHEN w.window_status = 'rebuilding'
        THEN 'must_control'

        -- Win-now teams near tax need creative solutions
        WHEN f.distance_to_tax_threshold < 5000000 AND w.window_status IN ('win_now', 'contending')
        THEN 'tax_threshold_aware'

        -- Roster crunch even with money
        WHEN r.roster_flexibility = 'constrained'
        THEN 'roster_constrained'

        -- Otherwise flexible
        ELSE 'flexible'
    END as trade_constraint_type,

    -- Capacity score (0-100, higher = more capacity)
    CAST(
        -- Financial component (0-50 points)
        CASE
            WHEN f.available_2026 > 50000000 THEN 50
            WHEN f.available_2026 > 20000000 THEN 35
            WHEN f.available_2026 > 0 THEN 20
            ELSE 0
        END +
        -- Roster component (0-30 points)
        CASE
            WHEN r.available_40man_spots >= 3 AND r.roster_crunch_score < 30 THEN 30
            WHEN r.available_40man_spots >= 1 AND r.roster_crunch_score < 60 THEN 15
            ELSE 0
        END +
        -- Window component (0-20 points)
        CASE
            WHEN w.window_status IN ('win_now', 'contending') THEN 20
            WHEN w.window_status = 'opening' THEN 10
            ELSE 0
        END
    AS INTEGER) as trade_capacity_score,

    -- Acquisition capacity tier
    CASE
        WHEN (
            CASE
                WHEN f.available_2026 > 50000000 THEN 50
                WHEN f.available_2026 > 20000000 THEN 35
                WHEN f.available_2026 > 0 THEN 20
                ELSE 0
            END +
            CASE
                WHEN r.available_40man_spots >= 3 AND r.roster_crunch_score < 30 THEN 30
                WHEN r.available_40man_spots >= 1 AND r.roster_crunch_score < 60 THEN 15
                ELSE 0
            END +
            CASE
                WHEN w.window_status IN ('win_now', 'contending') THEN 20
                WHEN w.window_status = 'opening' THEN 10
                ELSE 0
            END
        ) >= 70 THEN 'aggressive_buyer'
        WHEN (
            CASE
                WHEN f.available_2026 > 50000000 THEN 50
                WHEN f.available_2026 > 20000000 THEN 35
                WHEN f.available_2026 > 0 THEN 20
                ELSE 0
            END +
            CASE
                WHEN r.available_40man_spots >= 3 AND r.roster_crunch_score < 30 THEN 30
                WHEN r.available_40man_spots >= 1 AND r.roster_crunch_score < 60 THEN 15
                ELSE 0
            END +
            CASE
                WHEN w.window_status IN ('win_now', 'contending') THEN 20
                WHEN w.window_status = 'opening' THEN 10
                ELSE 0
            END
        ) >= 40 THEN 'selective_buyer'
        WHEN (
            CASE
                WHEN f.available_2026 > 50000000 THEN 50
                WHEN f.available_2026 > 20000000 THEN 35
                WHEN f.available_2026 > 0 THEN 20
                ELSE 0
            END +
            CASE
                WHEN r.available_40man_spots >= 3 AND r.roster_crunch_score < 30 THEN 30
                WHEN r.available_40man_spots >= 1 AND r.roster_crunch_score < 60 THEN 15
                ELSE 0
            END +
            CASE
                WHEN w.window_status IN ('win_now', 'contending') THEN 20
                WHEN w.window_status = 'opening' THEN 10
                ELSE 0
            END
        ) >= 20 THEN 'constrained'
        ELSE 'seller'
    END as acquisition_capacity_tier

FROM {{ ref('core_team_financials') }} f
INNER JOIN {{ ref('core_40man_status') }} r ON f.team_code = r.team_code
INNER JOIN {{ ref('mart_team_competitive_windows') }} w ON f.team_code = w.team_code
ORDER BY trade_capacity_score DESC
