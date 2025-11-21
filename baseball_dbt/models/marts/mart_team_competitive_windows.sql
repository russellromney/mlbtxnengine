-- Team competitive window classification (algorithmic)
--
-- Classifies each team's competitive window based on:
-- - Core players' contract control timeline (years to FA)
-- - Prospect system strength and ETA
-- - Current roster quality and age
--
-- Window Types:
-- - win_now (0-2 years): Premium on immediate production
-- - competing (2-4 years): Balanced present/future
-- - opening (3-5 years): Building toward contention
-- - rebuilding: Maximize future value

{{ config(materialized='table') }}

WITH roster_control AS (
    -- Analyze contract control for core players (2+ WAR projected)
    SELECT
        team_code,

        -- Core players (2+ WAR)
        COUNT(CASE WHEN proj_war >= 2.0 THEN 1 END) as num_core_players,

        -- Average years of control for core
        AVG(CASE WHEN proj_war >= 2.0 THEN years_of_control_remaining END) as avg_core_years_control,

        -- Number of core players by control timeline
        COUNT(CASE WHEN proj_war >= 2.0 AND years_of_control_remaining < 2 THEN 1 END) as core_expiring_soon,
        COUNT(CASE WHEN proj_war >= 2.0 AND years_of_control_remaining >= 4 THEN 1 END) as core_long_term,

        -- Pre-arb core (cheap, controllable talent)
        COUNT(CASE WHEN proj_war >= 2.0 AND contract_status = 'pre_arb' THEN 1 END) as core_pre_arb,

        -- Total projected WAR from roster
        SUM(proj_war) as total_projected_war,

        -- Average age of core
        AVG(CASE WHEN proj_war >= 2.0 THEN age END) as avg_core_age

    FROM {{ ref('core_roster_status') }}
    GROUP BY team_code
),

prospect_system AS (
    -- Analyze prospect system strength and ETA
    SELECT
        team_code,

        -- Count prospects by tier
        COUNT(CASE WHEN fv >= 60 THEN 1 END) as num_top_prospects,  -- FV 60+ (elite)
        COUNT(CASE WHEN fv >= 50 THEN 1 END) as num_solid_prospects, -- FV 50+ (solid)
        COUNT(CASE WHEN fv >= 45 THEN 1 END) as num_prospects,       -- FV 45+ (all prospects)

        -- Estimate ETA (simplified: assume top prospects 1-2 years away)
        -- In reality would use actual ETA field, but using tier as proxy
        AVG(CASE WHEN fv >= 50 THEN 2.0 ELSE 3.5 END) as avg_prospect_eta,

        -- Prospect system quality score
        -- Elite prospect = 3 pts, Solid = 2 pts, Other = 1 pt
        SUM(
            CASE
                WHEN fv >= 60 THEN 3.0
                WHEN fv >= 50 THEN 2.0
                WHEN fv >= 45 THEN 1.0
                ELSE 0.0
            END
        ) as prospect_system_score

    FROM {{ ref('stg_prospects_unified') }}
    WHERE ranking_year = {{ var("target_season", 2025) }}  -- Current year prospects
    GROUP BY team_code
),

team_analysis AS (
    -- Combine roster and prospect analysis
    SELECT
        ROW_NUMBER() OVER (ORDER BY r.team_code) as teamid,  -- Generate unique team ID
        r.team_code,

        -- Roster metrics
        r.num_core_players,
        r.avg_core_years_control,
        r.core_expiring_soon,
        r.core_long_term,
        r.core_pre_arb,
        r.total_projected_war,
        r.avg_core_age,

        -- Prospect metrics
        COALESCE(p.num_top_prospects, 0) as num_top_prospects,
        COALESCE(p.num_solid_prospects, 0) as num_solid_prospects,
        COALESCE(p.avg_prospect_eta, 5.0) as avg_prospect_eta,
        COALESCE(p.prospect_system_score, 0) as prospect_system_score

    FROM roster_control r
    LEFT JOIN prospect_system p
        ON r.team_code = p.team_code
),

window_classification AS (
    SELECT
        *,

        -- Window classification algorithm
        CASE
            -- WIN-NOW: Short control window + weak farm = all-in mode
            WHEN avg_core_years_control < 2.5
             AND num_core_players >= 5
             AND prospect_system_score < 15
            THEN 'win_now'

            -- WIN-NOW: Elite core + aging + time is now
            WHEN avg_core_age >= 29
             AND total_projected_war >= 30
             AND core_expiring_soon >= 3
            THEN 'win_now'

            -- COMPETING: Balanced control + decent prospects
            WHEN avg_core_years_control BETWEEN 2.5 AND 4.5
             AND num_core_players >= 4
             AND total_projected_war >= 25
            THEN 'competing'

            -- COMPETING: Young core with some control
            WHEN avg_core_age < 28
             AND core_long_term >= 4
             AND total_projected_war >= 22
            THEN 'competing'

            -- OPENING: Strong prospects arriving soon
            WHEN num_top_prospects >= 3
             AND avg_prospect_eta <= 2.5
             AND num_core_players >= 3
            THEN 'opening'

            -- OPENING: Young players developing
            WHEN core_pre_arb >= 4
             AND avg_core_age < 26
            THEN 'opening'

            -- REBUILDING: Weak MLB, strong prospects
            WHEN total_projected_war < 20
             AND prospect_system_score >= 20
            THEN 'rebuilding'

            -- REBUILDING: No core, building for future
            WHEN num_core_players < 3
            THEN 'rebuilding'

            -- Default: COMPETING (balanced)
            ELSE 'competing'

        END as window_status,

        -- Window confidence score (0-100)
        -- How confident are we in this classification?
        CASE
            WHEN avg_core_years_control < 2.0 AND core_expiring_soon >= 4 THEN 95  -- Clearly win-now
            WHEN total_projected_war < 18 AND prospect_system_score >= 25 THEN 90  -- Clearly rebuilding
            WHEN num_top_prospects >= 4 AND avg_prospect_eta <= 2.0 THEN 85        -- Clearly opening
            ELSE 70  -- Moderate confidence
        END as window_confidence

    FROM team_analysis
),

-- Calculate valuation multipliers for each window
valuation_multipliers AS (
    SELECT
        *,

        -- Immediate WAR multiplier (applies to current season production)
        CASE window_status
            WHEN 'win_now' THEN 1.3      -- 30% premium on immediate help
            WHEN 'competing' THEN 1.0     -- Neutral
            WHEN 'opening' THEN 0.8       -- 20% discount on immediate help
            WHEN 'rebuilding' THEN 0.5    -- 50% discount (doesn't help us now)
        END as immediate_war_multiplier,

        -- Prospect value multiplier (applies to prospects and young players)
        CASE window_status
            WHEN 'win_now' THEN 0.5       -- 50% discount on prospects (too slow)
            WHEN 'competing' THEN 0.9      -- Slight discount
            WHEN 'opening' THEN 1.2        -- 20% premium (perfect timing)
            WHEN 'rebuilding' THEN 1.5     -- 50% premium (maximize future value)
        END as prospect_value_multiplier,

        -- Years of control multiplier
        CASE window_status
            WHEN 'win_now' THEN 0.7        -- Don't care about long-term control
            WHEN 'competing' THEN 1.0      -- Balanced
            WHEN 'opening' THEN 1.3        -- Premium on long-term control
            WHEN 'rebuilding' THEN 1.5     -- Only want controlled players
        END as control_value_multiplier,

        -- Risk tolerance (0-100, higher = more willing to take risks)
        CASE window_status
            WHEN 'win_now' THEN 80         -- Accept high-risk, high-reward
            WHEN 'competing' THEN 50       -- Moderate risk
            WHEN 'opening' THEN 30         -- Low risk, prefer upside
            WHEN 'rebuilding' THEN 40      -- Moderate risk on prospects
        END as risk_tolerance

    FROM window_classification
),

-- Add descriptive context
final AS (
    SELECT
        *,

        -- Window description
        CASE window_status
            WHEN 'win_now' THEN 'Core players expiring soon. All-in mode: prioritize immediate impact over future cost.'
            WHEN 'competing' THEN 'Balanced control window. Compete sustainably: balance present and future value.'
            WHEN 'opening' THEN 'Prospects arriving soon. Building toward contention: add complementary pieces, don''t mortgage future.'
            WHEN 'rebuilding' THEN 'Weak MLB roster. Maximize future value: trade veterans for prospects, only add players for next window.'
        END as window_description,

        -- Strategy recommendations
        CASE window_status
            WHEN 'win_now' THEN 'Trade prospects aggressively. Accept salary commitments. Prioritize proven veterans.'
            WHEN 'competing' THEN 'Keep top prospects. Prefer players with 2-3+ years control. Balance additions.'
            WHEN 'opening' THEN 'Develop prospects. Add young complementary pieces. Avoid blocking top prospects.'
            WHEN 'rebuilding' THEN 'Trade all expiring contracts. Stockpile prospects. Take on salary dumps for picks.'
        END as strategy_recommendation

    FROM valuation_multipliers
)

SELECT
    -- Team identifiers
    teamid,
    team_code,

    -- Window classification
    window_status,
    window_confidence,
    window_description,
    strategy_recommendation,

    -- Roster analysis
    num_core_players,
    avg_core_years_control,
    core_expiring_soon,
    core_long_term,
    core_pre_arb,
    total_projected_war,
    avg_core_age,

    -- Prospect analysis
    num_top_prospects,
    num_solid_prospects,
    avg_prospect_eta,
    prospect_system_score,

    -- Valuation multipliers
    immediate_war_multiplier,
    prospect_value_multiplier,
    control_value_multiplier,
    risk_tolerance

FROM final

ORDER BY
    CASE window_status
        WHEN 'win_now' THEN 1
        WHEN 'competing' THEN 2
        WHEN 'opening' THEN 3
        WHEN 'rebuilding' THEN 4
    END,
    total_projected_war DESC
