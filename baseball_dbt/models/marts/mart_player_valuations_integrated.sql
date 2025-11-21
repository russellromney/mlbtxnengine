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
-- ✅ Factor #1: Park Factors Adjustment
-- ✅ Factor #2: Catcher Defense Adjustment
-- ✅ Factor #3: Prospect Trade Value
-- ✅ Factor #4: Plate Discipline
-- ✅ Factor #5: Durability
-- ✅ Factor #6: Market Comps Validation (used in baseline)
-- ⚠️  Factor #7: Rule 5 Eligibility (DATA ONLY - trade urgency removed, team-context specific)
-- ✅ Factor #8: Pitcher Stuff Trends
-- ✅ Factor #9: Position Scarcity
-- ⚠️  Factor #10: Prospect Blocking (DATA ONLY - not in valuation, team-context specific)
-- ✅ Factor #11: Team Control (multiplicative factor)
-- ✅ Factor #12: Baserunning Value (Tier 2)
-- ✅ Factor #13: Performance History/Track Record (Tier 2, multiplicative)
-- ✅ Factor #14: Arm Strength (Tier 2)
-- ✅ Factor #15: Positional Flexibility (Tier 2)
-- ✅ Factor #16: Defensive Competency (Tier 2, multiplies position scarcity)
-- ✅ Factor #17: Contact Quality - Talent vs Results Gap (Tier 2)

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

-- FACTOR #1: Park Factors Adjustment
-- Adjusts player value based on ballpark environment (hitter/pitcher friendly)
-- Players in hitter-friendly parks (Coors) get inflated stats → deflate value
-- Players in pitcher-friendly parks (Oracle) get suppressed stats → inflate value
-- Formula: WAR × (park_adjustment - 1) × $/WAR = park adjustment value
-- Example: Rockies hitter with 4 WAR at Coors (0.885 adjustment)
--          Adjustment = 4 × (0.885 - 1) × $8M = 4 × -0.115 × $8M = -$3.68M (deflate)
park_factors_adjustments AS (
    SELECT
        bv.player_id,
        bv.player_name,
        bv.team,
        bv.player_type,
        bv.war,
        pf.team_code as park_team,
        pf.basic_factor,
        pf.hr_factor,
        pf.fip_factor,
        pf.park_tier,
        pf.park_type,
        pf.hitter_park_adjustment,
        pf.hr_park_adjustment,
        pf.pitcher_park_adjustment,
        pf.is_extreme_park,

        -- Calculate park factor value adjustment
        -- For hitters: Use hitter_park_adjustment (basic factor)
        -- For pitchers: Use pitcher_park_adjustment (FIP factor)
        -- Formula: WAR × (adjustment - 1.0) × $/WAR
        CASE
            WHEN bv.player_type = 'pitcher' THEN
                COALESCE(bv.war, 0) * (pf.pitcher_park_adjustment - 1.0) * 8000000
            ELSE
                -- Hitter: Use basic park adjustment
                COALESCE(bv.war, 0) * (pf.hitter_park_adjustment - 1.0) * 8000000
        END as park_factor_adjustment

    FROM baseline_valuations bv
    LEFT JOIN {{ ref('core_park_factors') }} pf
        ON bv.team = pf.team_code
        AND pf.projection_year = {{ var("target_season", 2026) }}  -- Join to appropriate projection year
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

-- FACTOR #7: Rule 5 Eligibility (DATA ONLY - not used in valuation)
-- NOTE: Trade urgency is team-context specific, not ceteris paribus player value
-- Kept as data for team-context layer, but NOT included in integrated_surplus_value
-- Eligibility data: is_rule5_eligible, pressure tier, trade urgency flags
rule5_adjustments AS (
    SELECT
        player_id,
        player_name,
        is_rule5_eligible,
        rule5_pressure_tier,
        rule5_trade_urgency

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

-- FACTOR #9: Position Scarcity Adjustment (Component-Based Valuation)
-- Position scarcity (supply/demand) affects player value
-- Components captured:
--  - Market premium for scarce positions: C, SS, CF command premium vs. 1B, DH
--  - Positional value economics: Fewer quality players at position = higher value
-- Values: Premium scarcity (C, SS, CF) ~+$1-2M, Elevated ~+$0.5-1M, Average ~$0, Abundant (1B, DH) ~-$0.5-1M
-- Note: Position determined from fielding stats (primary position by innings) or prospect position
player_primary_positions AS (
    -- Get primary position for MLB players from fielding stats (2023-2024)
    SELECT
        player_id,
        player_name,
        position as primary_position
    FROM (
        SELECT
            player_id,
            player_name,
            position,
            SUM(innings) as total_innings,
            ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY SUM(innings) DESC) as rn
        FROM raw_fielding_stats
        WHERE season IN (2023, 2024)
          AND innings >= 50
        GROUP BY player_id, player_name, position
    )
    WHERE rn = 1
),

position_scarcity_adjustments AS (
    SELECT
        COALESCE(pp.player_id, pr.player_id) as player_id,
        COALESCE(pp.primary_position, pr.position) as primary_position,
        ps.scarcity_score,
        ps.scarcity_tier,
        ps.scarcity_multiplier,
        ps.position_scarcity_value_component as position_scarcity_adjustment
    FROM {{ ref('core_position_scarcity') }} ps
    LEFT JOIN player_primary_positions pp
        ON ps.primary_position = pp.primary_position
    LEFT JOIN prospect_adjustments pr
        ON ps.primary_position = pr.position
),

-- FACTOR #10: Prospect Blocking (DATA ONLY - not used in valuation)
-- NOTE: This is team-context specific, not ceteris paribus player value
-- Kept as data for team-context layer, but NOT included in integrated_surplus_value
prospect_blocking_adjustments AS (
    SELECT
        player_id,
        player_name,
        blocking_tier,
        is_blocked,
        prospects_ahead,
        trade_urgency_score
    FROM {{ ref('core_prospect_blocking') }}
),

-- TIER 2 FACTOR: Baserunning Value
-- Elite baserunners add 0.5-1.0 WAR through BsR (baserunning runs above average)
-- Values: Elite ~$4-6M, Above avg ~$2-3M, Average ~$0, Poor ~-$2M
baserunning_adjustments AS (
    SELECT
        player_id,
        player_name,
        baserunning_value_adjustment,
        baserunning_tier,
        age_adjusted_bsr_war,
        blended_bsr
    FROM {{ ref('core_baserunning') }}
),

-- TIER 2 FACTOR: Performance History (Track Record)
-- Established players (3+ years) get premium, rookies get discount
-- This is MULTIPLICATIVE not additive
-- Values: Elite track record 1.10×, Established 1.05×, Developing 1.00×, Limited 0.90×, Unproven 0.80×
performance_history_adjustments AS (
    SELECT
        player_id,
        player_name,
        player_type,
        track_record_multiplier,
        consistency_multiplier,
        track_record_tier,
        seasons_played,
        reliability_score
    FROM {{ ref('core_performance_history') }}
),

-- TIER 2 FACTOR: Arm Strength
-- Elite throwing arms (OF, C, SS) add 0.3-0.6 WAR
-- Values: Elite arm ~$3-5M, Above avg ~$1-3M, Average ~$0, Poor ~-$1M
arm_strength_adjustments AS (
    SELECT
        player_id,
        player_name,
        arm_value_adjustment,
        arm_tier,
        position_arm_relevance,
        adjusted_arm_value,
        primary_position
    FROM {{ ref('core_arm_strength') }}
),

-- TIER 2 FACTOR: Positional Flexibility
-- Multi-position players add roster construction value
-- Values: Multi-position (3+) ~$2-4M bonus, Two-position ~$1-2M bonus
positional_flexibility_adjustments AS (
    SELECT
        player_id,
        player_name,
        position_flex_bonus_dollars,
        flexibility_type,
        total_positions,
        positions_played,
        flexibility_war_bonus
    FROM {{ ref('core_positional_flexibility_dollars') }}
),

-- TIER 2 FACTOR: Defensive Competency
-- Elite defenders at premium positions are more valuable
-- Multiplies position scarcity: elite SS defense amplifies scarcity premium
-- Multiplier: Elite 1.0×, Above Avg 0.85×, Average 0.7×, Below Avg 0.4×, Poor 0.15×
defensive_competency_adjustments AS (
    SELECT
        player_id,
        player_name,
        position,
        defensive_tier,
        defensive_percentile,
        defensive_multiplier,
        composite_defensive_score
    FROM {{ ref('core_defensive_competency') }}
),

-- TIER 2 FACTOR: Contact Quality (Talent vs. Results Gap)
-- Players with elite contact quality but poor results are undervalued (buy-low)
-- Players with weak contact but strong results are overvalued (sell-high)
-- Adjustment based on gap between expected (contact quality) and actual performance
contact_quality_adjustments AS (
    SELECT
        player_id,
        player_name,
        contact_quality_score,
        contact_quality_tier,
        performance_contact_gap,
        is_buy_low_candidate,
        is_sell_high_candidate,
        is_regression_candidate,
        -- Convert gap to dollar adjustment
        -- Large positive gap (underperforming contact) = positive adjustment
        -- Large negative gap (overperforming contact) = negative adjustment
        -- Scale: ±15 percentile points = ±$1.5M (±$100k per percentile point)
        CASE
            WHEN performance_contact_gap > 15 THEN -1500000  -- Regression risk
            WHEN performance_contact_gap > 10 THEN -1000000
            WHEN performance_contact_gap > 5 THEN -500000
            WHEN performance_contact_gap < -15 THEN 1500000  -- Breakout candidate
            WHEN performance_contact_gap < -10 THEN 1000000
            WHEN performance_contact_gap < -5 THEN 500000
            ELSE 0
        END as contact_quality_adjustment
    FROM {{ ref('core_contact_quality') }}
),

-- FACTOR #11: Team Control (Multiplicative Factor)
-- Team control is THE most fundamental trade value driver
-- Unlike other factors (additive), control is multiplicative - scales entire value
-- Components captured:
--  - Years of control remaining (through arb, pre-arb, or contracts)
--  - Control class: Pre-arb (highest value), Arb-eligible, Signed FA
--  - Contract optionality: Team options (add value), Player options (reduce value)
-- Values: Long control (5+ years) = 1.5-1.75×, Medium (3-4) = 1.2-1.3×, Rental (1) = 0.6-0.8×
team_control_adjustments AS (
    SELECT
        player_id,
        player_name,
        service_time,
        years_control_remaining,
        control_class,
        control_tier,
        tradability,
        control_multiplier,
        surplus_years,
        control_notes
    FROM {{ ref('core_team_control') }}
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

        -- Factor #1: Park Factors
        COALESCE(pfa.park_factor_adjustment, 0) as park_factor_adjustment,
        pfa.park_tier,
        pfa.park_type,
        pfa.basic_factor,
        pfa.hr_factor,
        pfa.fip_factor,
        pfa.hitter_park_adjustment,
        pfa.pitcher_park_adjustment,
        pfa.is_extreme_park,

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

        -- Factor #7: Rule 5 Eligibility (DATA ONLY - not in valuation)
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

        -- Factor #9: Position Scarcity
        COALESCE(psa.position_scarcity_adjustment, 0) as position_scarcity_adjustment,
        psa.primary_position,
        psa.scarcity_score,
        psa.scarcity_tier,
        psa.scarcity_multiplier,

        -- Factor #10: Prospect Blocking (DATA ONLY - not in valuation)
        pb.blocking_tier,
        pb.is_blocked,
        pb.prospects_ahead,
        pb.trade_urgency_score,

        -- Factor #11: Team Control (Multiplicative)
        tc.service_time,
        tc.years_control_remaining,
        tc.control_class,
        tc.control_tier,
        tc.tradability,
        COALESCE(tc.control_multiplier, 1.0) as control_multiplier,
        tc.surplus_years,

        -- TIER 2 Factor: Baserunning
        COALESCE(br.baserunning_value_adjustment, 0) as baserunning_adjustment,
        br.baserunning_tier,
        br.age_adjusted_bsr_war,
        br.blended_bsr,

        -- TIER 2 Factor: Performance History (multiplicative)
        COALESCE(ph.track_record_multiplier, 1.0) as track_record_multiplier,
        COALESCE(ph.consistency_multiplier, 1.0) as consistency_multiplier,
        ph.track_record_tier,
        ph.seasons_played,
        ph.reliability_score,

        -- TIER 2 Factor: Arm Strength
        COALESCE(arm.arm_value_adjustment, 0) as arm_strength_adjustment,
        arm.arm_tier,
        arm.position_arm_relevance,
        arm.adjusted_arm_value,

        -- TIER 2 Factor: Positional Flexibility
        COALESCE(pf.position_flex_bonus_dollars, 0) as position_flex_adjustment,
        pf.flexibility_type,
        pf.total_positions,
        pf.positions_played,
        pf.flexibility_war_bonus,

        -- TIER 2 Factor: Defensive Competency (multiplies position scarcity)
        dc.defensive_tier,
        dc.defensive_percentile,
        COALESCE(dc.defensive_multiplier, 0.7) as defensive_multiplier,
        dc.composite_defensive_score,

        -- TIER 2 Factor: Contact Quality
        COALESCE(cq.contact_quality_adjustment, 0) as contact_quality_adjustment,
        cq.contact_quality_score,
        cq.contact_quality_tier,
        cq.performance_contact_gap,
        cq.is_buy_low_candidate,
        cq.is_sell_high_candidate,
        cq.is_regression_candidate,

        -- INTEGRATED SURPLUS VALUE (with all factors applied + team control multiplier)
        -- For prospects, use MAX of baseline OR prospect value (whichever is higher)
        -- This captures elite prospects whose trade value exceeds projected WAR value
        -- Example: Roki Sasaki might project 2 WAR but be worth $105M due to upside/control
        --
        -- Team control is multiplicative (not additive) - scales the entire value
        -- Formula: (Baseline/Prospect + Additive Adjustments) × Control Multiplier
        (CASE
            WHEN pr.prospect_trade_value IS NOT NULL THEN
                -- Prospect: use max of baseline or prospect value
                -- SQLite doesn't have MAX() function for scalars, use CASE
                CASE
                    WHEN pr.prospect_trade_value > COALESCE(bv.baseline_surplus_value, 0) THEN
                        pr.prospect_trade_value
                        + COALESCE(pfa.park_factor_adjustment, 0)
                        + COALESCE(cd.catcher_defense_value_adjustment, 0)
                        + COALESCE(rp.performance_adjustment, 0)
                        + COALESCE(pd.plate_discipline_adjustment, 0)
                        + COALESCE(dur.durability_adjustment, 0)
                        + COALESCE(ps.pitcher_stuff_adjustment, 0)
                        + (COALESCE(psa.position_scarcity_adjustment, 0) * COALESCE(dc.defensive_multiplier, 0.7))
                        + COALESCE(br.baserunning_value_adjustment, 0)
                        + COALESCE(arm.arm_value_adjustment, 0)
                        + COALESCE(pf.position_flex_bonus_dollars, 0)
                        + COALESCE(cq.contact_quality_adjustment, 0)
                    ELSE
                        COALESCE(bv.baseline_surplus_value, 0)
                        + COALESCE(pfa.park_factor_adjustment, 0)
                        + COALESCE(cd.catcher_defense_value_adjustment, 0)
                        + COALESCE(rp.performance_adjustment, 0)
                        + COALESCE(pd.plate_discipline_adjustment, 0)
                        + COALESCE(dur.durability_adjustment, 0)
                        + COALESCE(ps.pitcher_stuff_adjustment, 0)
                        + (COALESCE(psa.position_scarcity_adjustment, 0) * COALESCE(dc.defensive_multiplier, 0.7))
                        + COALESCE(br.baserunning_value_adjustment, 0)
                        + COALESCE(arm.arm_value_adjustment, 0)
                        + COALESCE(pf.position_flex_bonus_dollars, 0)
                        + COALESCE(cq.contact_quality_adjustment, 0)
                END
            ELSE
                -- Standard player: baseline + adjustments
                COALESCE(bv.baseline_surplus_value, 0)
                + COALESCE(pfa.park_factor_adjustment, 0)
                + COALESCE(cd.catcher_defense_value_adjustment, 0)
                + COALESCE(rp.performance_adjustment, 0)
                + COALESCE(pd.plate_discipline_adjustment, 0)
                + COALESCE(dur.durability_adjustment, 0)
                + COALESCE(ps.pitcher_stuff_adjustment, 0)
                + COALESCE(psa.position_scarcity_adjustment, 0)
                + COALESCE(br.baserunning_value_adjustment, 0)
                + COALESCE(arm.arm_value_adjustment, 0)
        END) * COALESCE(tc.control_multiplier, 1.0)
             * COALESCE(ph.track_record_multiplier, 1.0)
             * COALESCE(ph.consistency_multiplier, 1.0) as integrated_surplus_value

    FROM baseline_valuations bv
    FULL OUTER JOIN prospect_adjustments pr
        ON bv.player_id = pr.player_id
    LEFT JOIN park_factors_adjustments pfa
        ON COALESCE(bv.player_id, pr.player_id) = pfa.player_id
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
    LEFT JOIN position_scarcity_adjustments psa
        ON COALESCE(bv.player_id, pr.player_id) = psa.player_id
    LEFT JOIN prospect_blocking_adjustments pb
        ON COALESCE(bv.player_id, pr.player_id) = pb.player_id
    LEFT JOIN team_control_adjustments tc
        ON COALESCE(bv.player_id, pr.player_id) = tc.player_id
    LEFT JOIN baserunning_adjustments br
        ON COALESCE(bv.player_id, pr.player_id) = br.player_id
    LEFT JOIN performance_history_adjustments ph
        ON COALESCE(bv.player_id, pr.player_id) = ph.player_id
    LEFT JOIN arm_strength_adjustments arm
        ON COALESCE(bv.player_id, pr.player_id) = arm.player_id
    LEFT JOIN positional_flexibility_adjustments pf
        ON COALESCE(bv.player_id, pr.player_id) = pf.player_id
    LEFT JOIN defensive_competency_adjustments dc
        ON COALESCE(bv.player_id, pr.player_id) = dc.player_id
    LEFT JOIN contact_quality_adjustments cq
        ON COALESCE(bv.player_id, pr.player_id) = cq.player_id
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
    ROUND(park_factor_adjustment, 0) AS park_factor_adjustment,
    ROUND(catcher_defense_adjustment, 0) AS catcher_defense_adjustment,
    ROUND(prospect_trade_value, 0) AS prospect_trade_value,
    ROUND(performance_adjustment, 0) AS performance_adjustment,
    ROUND(plate_discipline_adjustment, 0) AS plate_discipline_adjustment,
    ROUND(durability_adjustment, 0) AS durability_adjustment,
    ROUND(pitcher_stuff_adjustment, 0) AS pitcher_stuff_adjustment,
    ROUND(position_scarcity_adjustment, 0) AS position_scarcity_adjustment,
    ROUND(integrated_surplus_value, 0) AS integrated_surplus_value,

    -- Metadata for debugging
    park_tier,
    park_type,
    ROUND(basic_factor, 1) as park_basic_factor,
    ROUND(hr_factor, 1) as park_hr_factor,
    ROUND(fip_factor, 1) as park_fip_factor,
    ROUND(hitter_park_adjustment, 3) as hitter_park_adjustment,
    ROUND(pitcher_park_adjustment, 3) as pitcher_park_adjustment,
    is_extreme_park,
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
    primary_position,
    ROUND(scarcity_score, 1) as scarcity_score,
    scarcity_tier,
    ROUND(scarcity_multiplier, 2) as scarcity_multiplier,

    -- Factor #10: Prospect Blocking (DATA ONLY - not in valuation)
    blocking_tier,
    is_blocked,
    prospects_ahead,
    ROUND(trade_urgency_score, 0) as trade_urgency_score,

    -- Factor #11: Team Control
    service_time,
    ROUND(years_control_remaining, 1) as years_control_remaining,
    control_class,
    control_tier,
    ROUND(control_multiplier, 2) as control_multiplier,
    ROUND(surplus_years, 1) as surplus_years,
    tradability as control_tradability,

    -- TIER 2 Factor #12: Baserunning
    ROUND(baserunning_adjustment, 0) AS baserunning_adjustment,
    baserunning_tier,
    ROUND(age_adjusted_bsr_war, 2) AS baserunning_war,

    -- TIER 2 Factor #14: Arm Strength
    ROUND(arm_strength_adjustment, 0) AS arm_strength_adjustment,
    arm_tier,
    position_arm_relevance,

    -- TIER 2 Factor #15: Positional Flexibility
    ROUND(position_flex_adjustment, 0) AS position_flex_adjustment,
    flexibility_type,
    total_positions,
    positions_played,

    -- TIER 2 Factor #16: Defensive Competency
    defensive_tier,
    ROUND(defensive_percentile, 1) AS defensive_percentile,
    ROUND(defensive_multiplier, 2) AS defensive_multiplier,

    -- TIER 2 Factor #17: Contact Quality
    ROUND(contact_quality_adjustment, 0) AS contact_quality_adjustment,
    contact_quality_tier,
    ROUND(performance_contact_gap, 1) AS performance_contact_gap,
    is_buy_low_candidate,
    is_sell_high_candidate,

    -- TIER 2 Factor #13: Performance History (multiplicative)
    ROUND(track_record_multiplier, 2) AS track_record_multiplier,
    ROUND(consistency_multiplier, 2) AS consistency_multiplier,
    track_record_tier,
    seasons_played,
    reliability_score,

    -- Trade value tier (based on integrated value)
    CASE
        WHEN integrated_surplus_value > 30000000 THEN 'Elite Asset'
        WHEN integrated_surplus_value > 15000000 THEN 'High Value'
        WHEN integrated_surplus_value > 5000000 THEN 'Positive Value'
        WHEN integrated_surplus_value > 0 THEN 'Slight Positive'
        WHEN integrated_surplus_value > -10000000 THEN 'Slight Negative'
        ELSE 'Negative Asset'
    END AS trade_value_tier,

    -- Tradability assessment (legacy - replaced by control_tradability)
    CASE
        WHEN team = 'FA' THEN 'Free Agent'
        WHEN contract_type LIKE '%Arbitration%' THEN 'Arbitration - High Value'
        WHEN contract_type = 'Pre-Arbitration' THEN 'Pre-Arb - Highest Value'
        WHEN years_remaining >= 3 AND integrated_surplus_value > 10000000 THEN 'Long Control - Valuable'
        WHEN years_remaining <= 1 THEN 'Expiring - Rental'
        WHEN integrated_surplus_value < 0 THEN 'Bad Contract'
        ELSE 'Standard'
    END AS tradability_legacy

FROM integrated_valuations
WHERE team != 'FA' OR war > 1  -- Exclude low-value free agents
ORDER BY integrated_surplus_value DESC NULLS LAST
