-- Integrated Player Valuations
--
-- Combines all valuation factors into comprehensive player trade values
-- Methodology documented in docs/valuation_methodology.md
--
-- BASELINE: WAR × $/WAR (from market comps) - Salary = Surplus Value
-- Then apply factor-based adjustments to capture nuances not in WAR/salary alone
--
-- Integration Status:
-- ✅ Baseline (WAR × $/WAR from market comps)
-- ✅ Factor #2: Catcher Defense Adjustment
-- ✅ Factor #3: Prospect Trade Value
-- ✅ Factor #4: Plate Discipline
-- ✅ Factor #5: Durability
-- ✅ Factor #6: Market Comps Validation (used in baseline)
-- ✅ Factor #7: Rule 5 Eligibility
-- ✅ Factor #8: Pitcher Stuff Trends
-- ⏳ Factor #9: Position Scarcity (TODO)
-- ⏳ Factor #10: Prospect Blocking (TODO)

{{ config(materialized='table') }}

WITH player_projections AS (
    -- Projected WAR for 2026 season
    SELECT
        player_id,
        player_name,
        team,
        war,
        player_type
    FROM {{ ref('stg_projections') }}
    WHERE system_id = '{{ var("projection_system", "steamer") }}'
      AND projection_season = {{ var("target_season", 2026) }}
),

actual_2025_performance AS (
    -- Actual 2025 WAR performance (more recent/reliable than projections)
    -- Only hitters (raw_historical_batting), pitchers would need separate table
    SELECT
        player_id,
        player_name,
        war as war_2025,
        'hitter' as player_type_2025
    FROM raw_historical_batting
    WHERE season = 2025
      AND pa >= 100  -- Minimum playing time threshold (100 PA)
),

player_contracts AS (
    -- Current contract details
    SELECT
        playerid as player_id,
        player_name,
        team_code,
        salary_2026,
        aav,
        years_total,
        end_season,
        contract_type
    FROM raw_contracts
    WHERE season = {{ var("target_season", 2026) }}
),

market_comps AS (
    -- Get average $/WAR by player type and tier from market comps analysis
    SELECT
        player_type,
        war_tier,
        AVG(dollars_per_war) as avg_dollar_per_war
    FROM {{ ref('core_market_comps') }}
    GROUP BY player_type, war_tier
),

baseline_valuations AS (
    SELECT
        COALESCE(p.player_id, c.player_id) AS player_id,
        COALESCE(p.player_name, c.player_name) AS player_name,
        COALESCE(p.team, c.team_code) AS team,
        p.player_type,
        p.war,
        c.salary_2026,
        c.aav,
        c.years_total AS years_remaining,
        c.end_season,
        c.contract_type,

        -- Determine WAR tier for market comp matching
        CASE
            WHEN p.war >= 5.0 THEN 'superstar'
            WHEN p.war >= 3.0 THEN 'star'
            WHEN p.war >= 2.0 THEN 'above_avg'
            WHEN p.war >= 1.0 THEN 'solid'
            ELSE 'replacement'
        END as war_tier,

        -- Get market-based $/WAR (more accurate than flat $8M)
        COALESCE(mc.avg_dollar_per_war, 8000000) as dollar_per_war,

        -- Baseline surplus value: (WAR × market $/WAR) - Salary
        (COALESCE(p.war, 0) * COALESCE(mc.avg_dollar_per_war, 8000000)) - COALESCE(c.salary_2026, 0) AS baseline_surplus_value

    FROM player_projections p
    FULL OUTER JOIN player_contracts c
        ON p.player_id = c.player_id
    LEFT JOIN market_comps mc
        ON p.player_type = mc.player_type
        AND CASE
            WHEN p.war >= 5.0 THEN 'superstar'
            WHEN p.war >= 3.0 THEN 'star'
            WHEN p.war >= 2.0 THEN 'above_avg'
            WHEN p.war >= 1.0 THEN 'solid'
            ELSE 'replacement'
        END = mc.war_tier
),

-- FACTOR #2: Catcher Defense Adjustment
-- Catchers with elite defense (framing, blocking, throwing) are more valuable
-- Adjust surplus value based on defensive WAR contribution
catcher_defense_adjustments AS (
    SELECT
        player_id,
        player_name,
        total_catcher_war as total_def_war_2yr,

        -- Convert defensive WAR to dollar adjustment
        -- Use same $/WAR as baseline (market-based)
        total_catcher_war * 8000000 as catcher_defense_value_adjustment,

        -- Classification for debugging/validation
        CASE
            WHEN total_catcher_war >= 2.0 THEN 'elite_defense'
            WHEN total_catcher_war >= 1.0 THEN 'above_avg_defense'
            WHEN total_catcher_war >= 0 THEN 'average_defense'
            ELSE 'below_avg_defense'
        END as catcher_defense_tier

    FROM {{ ref('core_catcher_defense') }}
),

-- FACTOR #3: Prospect Trade Value
-- Prospects without projections should be valued based on FV/ranking/ETA
-- This captures value for players not yet MLB-ready but with high trade value
prospect_adjustments AS (
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        mlb_rank,
        fv,
        eta,
        risk,

        -- Use neutral trade value (not team-adjusted for baseline valuation)
        trade_value_neutral as prospect_trade_value,

        value_tier as prospect_value_tier

    FROM {{ ref('core_prospect_trade_value') }}
),

-- FACTOR: Recent Performance Adjustment
-- Adjust valuation based on 2025 actual performance vs. projection
-- Positive = outperformed projection, Negative = underperformed
recent_performance_adjustments AS (
    SELECT
        a.player_id,
        a.player_name,
        a.war_2025,
        p.war as war_projected_2026,

        -- Performance delta: actual - projected
        -- Kurtz: 4.6 - 3.04 = +1.56 WAR outperformance
        -- Rushing: -0.1 - 0.72 = -0.82 WAR underperformance
        (a.war_2025 - COALESCE(p.war, 0)) as performance_delta_war,

        -- Convert delta to dollar adjustment
        -- Weight it 50% (half-credit) since one year is small sample
        (a.war_2025 - COALESCE(p.war, 0)) * 0.5 * 8000000 as performance_adjustment

    FROM actual_2025_performance a
    LEFT JOIN player_projections p ON a.player_id = p.player_id
),

-- FACTOR #4: Plate Discipline Adjustment (Component-Based Valuation)
-- Players with elite plate discipline (high BB%, low K%) are more valuable
-- Components captured:
--  - Durability: fewer strikeouts = longer playing career
--  - Aging curve: discipline holds up better than power as players age
--  - Consistency: elite-discipline players have lower WAR variance
--  - Contact adaptability: can adjust to pitcher adjustments and shifts
-- Values: Elite ~$3-3.5M, Above avg ~$1-2M, Average ~$0, Below avg ~-0.5M, Poor ~-$1.5M
plate_discipline_adjustments AS (
    SELECT
        player_id,
        player_name,
        discipline_score,
        bb_percentile,
        k_percentile,
        discipline_value_component as plate_discipline_adjustment,
        discipline_tier

    FROM {{ ref('core_plate_discipline') }}
),

-- FACTOR #5: Durability Adjustment (Component-Based Valuation)
-- Players who stay on the field consistently are more valuable
-- Components captured:
--  - Availability premium: games played consistency over 3 years
--  - Contract risk reduction: durable players = safer long-term investments
--  - Playoff reliability: iron man players available in September/October
--  - Roster flexibility: teams can plan lineups around durable players
-- Values: Iron man ~$2-3M, Durable ~$0.5-2M, Average ~$0, Injury-prone ~-$0.5-1M, Frequently injured ~-$1-2M
durability_adjustments AS (
    SELECT
        player_id,
        player_name,
        durability_score,
        avg_games_3yr,
        durability_value_component as durability_adjustment,
        durability_tier,
        durability_risk

    FROM {{ ref('core_durability') }}
),

-- FACTOR #7: Rule 5 Eligibility Adjustment (Component-Based Valuation)
-- Rule 5 draft pressure affects prospect valuations
-- Components captured:
--  - 40-man roster opportunity cost: High-value prospects create roster crunch
--  - Trade urgency premium: Teams may overpay to avoid losing for nothing
--  - Organizational constraints: Finite 40-man roster space
-- Values: Must protect ~-$1.5-2.5M (roster crunch), Trade urgency ~+$1.5M (seller desperation)
rule5_adjustments AS (
    SELECT
        player_id,
        player_name,
        is_rule5_eligible,
        rule5_pressure_tier,
        rule5_trade_urgency,
        rule5_value_component as rule5_adjustment

    FROM {{ ref('core_rule5_eligibility') }}
),

-- FACTOR #8: Pitcher Stuff Trends Adjustment (Component-Based Valuation)
-- Pitcher stuff trends (K/9 changes) signal injury risk or upside potential
-- Components captured:
--  - Injury risk premium/penalty: Sharp declines indicate hidden injury
--  - Aging curve signals: Gradual decline expected, sharp drops = sell urgency
--  - Sell urgency: Declining pitchers should be traded before collapse
--  - Buy-low opportunities: Temporary dips with stable peripherals
-- Values: Improving (young) ~+$2-3M, Stable ~$0, Sharp decline ~-$2-4M
pitcher_stuff_adjustments AS (
    SELECT
        player_id,
        player_name,
        current_k9,
        total_k9_change_3yr,
        stuff_trend,
        decline_risk,
        trade_signal,
        stuff_trends_value_component as pitcher_stuff_adjustment

    FROM {{ ref('core_pitcher_stuff_trends') }}
),

integrated_valuations AS (
    SELECT
        COALESCE(bv.player_id, pr.player_id) as player_id,
        COALESCE(bv.player_name, pr.player_name) as player_name,
        COALESCE(bv.team, pr.team_code) as team,
        bv.player_type,
        bv.war,
        bv.salary_2026,
        bv.aav,
        bv.years_remaining,
        bv.end_season,
        bv.contract_type,
        bv.war_tier,
        bv.dollar_per_war,
        bv.baseline_surplus_value,

        -- Factor #2: Catcher Defense
        COALESCE(cd.catcher_defense_value_adjustment, 0) as catcher_defense_adjustment,
        cd.catcher_defense_tier,

        -- Factor #3: Prospect Trade Value
        -- For prospects without projections, use prospect value instead of baseline
        -- Prospects already have "value" - don't subtract salary (they're not paid yet)
        pr.prospect_trade_value,
        pr.prospect_value_tier,
        pr.mlb_rank as prospect_mlb_rank,
        pr.fv as prospect_fv,
        pr.eta as prospect_eta,

        -- Recent Performance Adjustment
        rp.war_2025,
        rp.performance_delta_war,
        COALESCE(rp.performance_adjustment, 0) as performance_adjustment,

        -- Factor #4: Plate Discipline
        COALESCE(pd.plate_discipline_adjustment, 0) as plate_discipline_adjustment,
        pd.discipline_tier,
        pd.discipline_score,

        -- Factor #5: Durability
        COALESCE(dur.durability_adjustment, 0) as durability_adjustment,
        dur.durability_tier,
        dur.durability_score,
        dur.avg_games_3yr,

        -- Factor #7: Rule 5 Eligibility
        COALESCE(r5.rule5_adjustment, 0) as rule5_adjustment,
        r5.is_rule5_eligible,
        r5.rule5_pressure_tier,
        r5.rule5_trade_urgency,

        -- Factor #8: Pitcher Stuff Trends
        COALESCE(ps.pitcher_stuff_adjustment, 0) as pitcher_stuff_adjustment,
        ps.current_k9,
        ps.total_k9_change_3yr,
        ps.stuff_trend,
        ps.decline_risk,
        ps.trade_signal,

        -- INTEGRATED SURPLUS VALUE (with all factors applied)
        -- For prospects, use MAX of baseline OR prospect value (whichever is higher)
        -- This captures elite prospects whose trade value exceeds projected WAR value
        -- Example: Roki Sasaki might project 2 WAR but be worth $105M due to upside/control
        CASE
            WHEN pr.prospect_trade_value IS NOT NULL THEN
                -- Prospect: use max of baseline or prospect value
                -- SQLite doesn't have MAX() function for scalars, use CASE
                CASE
                    WHEN pr.prospect_trade_value > COALESCE(bv.baseline_surplus_value, 0) THEN
                        pr.prospect_trade_value
                        + COALESCE(cd.catcher_defense_value_adjustment, 0)
                        + COALESCE(rp.performance_adjustment, 0)
                        + COALESCE(pd.plate_discipline_adjustment, 0)
                        + COALESCE(dur.durability_adjustment, 0)
                        + COALESCE(r5.rule5_adjustment, 0)
                        + COALESCE(ps.pitcher_stuff_adjustment, 0)
                    ELSE
                        COALESCE(bv.baseline_surplus_value, 0)
                        + COALESCE(cd.catcher_defense_value_adjustment, 0)
                        + COALESCE(rp.performance_adjustment, 0)
                        + COALESCE(pd.plate_discipline_adjustment, 0)
                        + COALESCE(dur.durability_adjustment, 0)
                        + COALESCE(r5.rule5_adjustment, 0)
                        + COALESCE(ps.pitcher_stuff_adjustment, 0)
                END
            ELSE
                -- Standard player: baseline + adjustments
                COALESCE(bv.baseline_surplus_value, 0)
                + COALESCE(cd.catcher_defense_value_adjustment, 0)
                + COALESCE(rp.performance_adjustment, 0)
                + COALESCE(pd.plate_discipline_adjustment, 0)
                + COALESCE(dur.durability_adjustment, 0)
                + COALESCE(r5.rule5_adjustment, 0)
                + COALESCE(ps.pitcher_stuff_adjustment, 0)
        END as integrated_surplus_value

    FROM baseline_valuations bv
    FULL OUTER JOIN prospect_adjustments pr
        ON bv.player_id = pr.player_id
    LEFT JOIN catcher_defense_adjustments cd
        ON COALESCE(bv.player_id, pr.player_id) = cd.player_id
    LEFT JOIN recent_performance_adjustments rp
        ON COALESCE(bv.player_id, pr.player_id) = rp.player_id
    LEFT JOIN plate_discipline_adjustments pd
        ON COALESCE(bv.player_id, pr.player_id) = pd.player_id
    LEFT JOIN durability_adjustments dur
        ON COALESCE(bv.player_id, pr.player_id) = dur.player_id
    LEFT JOIN rule5_adjustments r5
        ON COALESCE(bv.player_id, pr.player_id) = r5.player_id
    LEFT JOIN pitcher_stuff_adjustments ps
        ON COALESCE(bv.player_id, pr.player_id) = ps.player_id
)

SELECT
    player_id,
    player_name,
    team,
    player_type,
    ROUND(war, 2) AS war,
    salary_2026,
    aav,
    years_remaining,
    end_season,
    contract_type,
    war_tier,
    ROUND(dollar_per_war, 0) as dollar_per_war,

    -- Valuation components
    ROUND(baseline_surplus_value, 0) AS baseline_surplus_value,
    ROUND(catcher_defense_adjustment, 0) AS catcher_defense_adjustment,
    ROUND(prospect_trade_value, 0) AS prospect_trade_value,
    ROUND(performance_adjustment, 0) AS performance_adjustment,
    ROUND(plate_discipline_adjustment, 0) AS plate_discipline_adjustment,
    ROUND(durability_adjustment, 0) AS durability_adjustment,
    ROUND(rule5_adjustment, 0) AS rule5_adjustment,
    ROUND(pitcher_stuff_adjustment, 0) AS pitcher_stuff_adjustment,
    ROUND(integrated_surplus_value, 0) AS integrated_surplus_value,

    -- Metadata for debugging
    catcher_defense_tier,
    prospect_value_tier,
    prospect_mlb_rank,
    ROUND(prospect_fv, 1) as prospect_fv,
    prospect_eta,
    ROUND(war_2025, 2) as war_2025_actual,
    ROUND(performance_delta_war, 2) as performance_delta_war,
    discipline_tier,
    ROUND(discipline_score, 1) as discipline_score,
    durability_tier,
    ROUND(durability_score, 1) as durability_score,
    ROUND(avg_games_3yr, 1) as avg_games_3yr,
    is_rule5_eligible,
    rule5_pressure_tier,
    rule5_trade_urgency,
    ROUND(current_k9, 1) as current_k9,
    ROUND(total_k9_change_3yr, 2) as total_k9_change_3yr,
    stuff_trend,
    decline_risk,
    trade_signal,

    -- Trade value tier (based on integrated value)
    CASE
        WHEN integrated_surplus_value > 30000000 THEN 'Elite Asset'
        WHEN integrated_surplus_value > 15000000 THEN 'High Value'
        WHEN integrated_surplus_value > 5000000 THEN 'Positive Value'
        WHEN integrated_surplus_value > 0 THEN 'Slight Positive'
        WHEN integrated_surplus_value > -10000000 THEN 'Slight Negative'
        ELSE 'Negative Asset'
    END AS trade_value_tier,

    -- Tradability assessment
    CASE
        WHEN team = 'FA' THEN 'Free Agent'
        WHEN contract_type LIKE '%Arbitration%' THEN 'Arbitration - High Value'
        WHEN contract_type = 'Pre-Arbitration' THEN 'Pre-Arb - Highest Value'
        WHEN years_remaining >= 3 AND integrated_surplus_value > 10000000 THEN 'Long Control - Valuable'
        WHEN years_remaining <= 1 THEN 'Expiring - Rental'
        WHEN integrated_surplus_value < 0 THEN 'Bad Contract'
        ELSE 'Standard'
    END AS tradability

FROM integrated_valuations
WHERE team != 'FA' OR war > 1  -- Exclude low-value free agents
ORDER BY integrated_surplus_value DESC NULLS LAST
