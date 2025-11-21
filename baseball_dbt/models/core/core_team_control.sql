-- Team control (years of control remaining, contract structure)
--
-- Team control is one of THE most important factors in trade value
-- A player with 5 years of control >> same player with 1 year
--
-- Key dimensions:
-- - Years of control remaining (through arbitration, pre-arb, or guaranteed contract)
-- - Control classification: Pre-arb (0-3 years service), Arb eligible (3-6), Free agent path (6+)
-- - Contract optionality: Team options, player options (team options add value)
-- - Tradability: Players with long control are more valuable trade chips
--
-- Why this matters:
-- - Pre-arb players cost ~$750K (near-minimum salary) for potential star production
-- - Arb players still below market but costs rising
-- - Free agents command full market value (no surplus unless discount contracts)
-- - Team options provide flexibility (team decides, not player)
-- - Long control = sustained value: 5 years of 4 WAR > 1 year of 5 WAR
--
-- Examples:
-- - Julio Rodriguez (8+ years control via extension): Elite asset
-- - Vladimir Guerrero Jr. (2 arb years left): Good value, but ticking clock
-- - Shohei Ohtani (expiring): Rental (unless extension), limited trade value
--
-- Trade market reality:
-- - Teams pay premium for control: same production, more years = exponentially more value
-- - Rentals (expiring contracts) only valuable to contenders, steep discount
-- - Pre-arb stars are unicorns: superstar production at league-minimum salary

{{ config(materialized='table') }}

WITH current_contracts AS (
    SELECT
        playerid as player_id,
        player_name,
        team_code,
        service_time,
        contract_type,
        end_season,
        salary_2026,
        has_club_option,
        has_player_option,
        has_vesting_option,
        is_free_agent
    FROM raw_contracts
    WHERE season = 2026  -- Current year contracts
),

team_control_calculations AS (
    SELECT
        player_id,
        player_name,
        team_code,
        service_time,
        contract_type,
        end_season,
        salary_2026,
        has_club_option,
        has_player_option,

        -- Years of control remaining (2026 baseline)
        -- Contract runs through end_season, so years remaining = end_season - 2026 + 1
        CASE
            WHEN end_season IS NOT NULL AND end_season >= 2026 THEN
                (end_season - 2026 + 1)
            WHEN service_time < 3.0 THEN
                -- Pre-arb: 3 years of pre-arb + 3 arb years - service time used
                (6.0 - service_time)
            WHEN service_time >= 3.0 AND service_time < 6.0 THEN
                -- Arb eligible: years until 6.0 service time (free agency)
                (6.0 - service_time)
            ELSE
                -- Free agent (6+ service time, no contract): 0 years control
                0.0
        END as years_control_remaining,

        -- Control classification
        -- Pre-arb (0-3 years service): Highest value, league minimum salary
        -- Arb eligible (3-6 years service): Rising salary, but still below market
        -- Free agent (6+ years): Full market salary, no surplus unless team-friendly deal
        CASE
            WHEN service_time < 3.0 THEN 'pre_arbitration'
            WHEN service_time >= 3.0 AND service_time < 6.0 THEN 'arbitration_eligible'
            WHEN service_time >= 6.0 AND contract_type IS NOT NULL THEN 'signed_free_agent'
            ELSE 'free_agent'
        END as control_class,

        -- Team option years (add flexibility/value)
        -- Team options are valuable: team decides to exercise (player has no say)
        CASE WHEN has_club_option = 1 THEN 1 ELSE 0 END as has_team_option,

        -- Player option years (reduce value)
        -- Player options reduce value: player can opt out if value rises
        CASE WHEN has_player_option = 1 THEN 1 ELSE 0 END as has_player_option_flag

    FROM current_contracts
)

SELECT
    player_id,
    player_name,
    team_code,
    service_time,
    contract_type,
    years_control_remaining,
    control_class,
    has_team_option,
    has_player_option_flag,

    -- Control tier (for easy filtering and value tiers)
    CASE
        WHEN years_control_remaining >= 5 THEN 'long_control'        -- 5+ years (elite asset)
        WHEN years_control_remaining >= 3 THEN 'medium_control'      -- 3-4 years (strong asset)
        WHEN years_control_remaining >= 2 THEN 'moderate_control'    -- 2 years (tradeable but ticking)
        WHEN years_control_remaining >= 1 THEN 'short_control'       -- 1 year (rental territory)
        ELSE 'expiring'                                               -- <1 year (pure rental)
    END as control_tier,

    -- Tradability assessment
    -- Long control + pre-arb/arb = elite trade chip
    -- Short control = rental (only valuable to contenders)
    CASE
        WHEN years_control_remaining >= 5 AND control_class IN ('pre_arbitration', 'arbitration_eligible') THEN 'elite_trade_chip'
        WHEN years_control_remaining >= 3 AND control_class IN ('pre_arbitration', 'arbitration_eligible') THEN 'premium_trade_chip'
        WHEN years_control_remaining >= 2 THEN 'tradeable'
        WHEN years_control_remaining >= 1 THEN 'rental'
        ELSE 'expiring_contract'
    END as tradability,

    -- Control multiplier (how much does control boost value?)
    -- Long control = exponential value increase
    -- Rental = steep discount (only contenders want, limited demand)
    --
    -- Logic:
    -- - 5+ years: 1.4-1.6× multiplier (sustained elite value)
    -- - 3-4 years: 1.2-1.3× (strong control window)
    -- - 2 years: 1.0-1.1× (decent control, approaching decision point)
    -- - 1 year: 0.6-0.8× (rental discount, limited buyer pool)
    -- - <1 year: 0.3-0.5× (pure rental, contenders only)
    --
    -- Additional bonuses:
    -- - Pre-arb: +0.1× (league minimum salary premium)
    -- - Team option: +0.05× (flexibility premium)
    -- - Player option: -0.05× (opt-out risk penalty)
    ROUND(
        CASE
            -- Long control (5+ years): 1.4-1.6× base
            WHEN years_control_remaining >= 6 THEN 1.6
            WHEN years_control_remaining >= 5 THEN 1.5

            -- Medium control (3-4 years): 1.2-1.3×
            WHEN years_control_remaining >= 4 THEN 1.3
            WHEN years_control_remaining >= 3 THEN 1.2

            -- Moderate control (2 years): 1.0-1.1×
            WHEN years_control_remaining >= 2 THEN 1.1

            -- Short control (1 year): 0.6-0.8× (rental discount)
            WHEN years_control_remaining >= 1 THEN 0.7

            -- Expiring (<1 year): 0.3-0.5× (steep rental discount)
            ELSE 0.4
        END +
        -- Pre-arb bonus (league minimum salary = huge surplus)
        CASE WHEN control_class = 'pre_arbitration' THEN 0.1 ELSE 0.0 END +
        -- Team option bonus (flexibility to extend control)
        CASE WHEN has_team_option = 1 THEN 0.05 ELSE 0.0 END -
        -- Player option penalty (opt-out risk)
        CASE WHEN has_player_option_flag = 1 THEN 0.05 ELSE 0.0 END,
        2
    ) as control_multiplier,

    -- Surplus multiplier years (how many years of surplus value?)
    -- Pre-arb/Arb players have surplus (production > salary)
    -- Free agents on market deals have minimal surplus (already paid fair value)
    --
    -- Surplus years = years where team gets value above salary cost
    -- Pre-arb: All years are surplus (league min salary)
    -- Arb: Partial surplus (below market, but rising)
    -- Free agent: Minimal surplus (market salary already)
    CASE
        WHEN control_class = 'pre_arbitration' THEN
            years_control_remaining  -- All pre-arb years are surplus
        WHEN control_class = 'arbitration_eligible' THEN
            years_control_remaining * 0.7  -- Arb years ~70% surplus (rising salaries)
        WHEN control_class = 'signed_free_agent' THEN
            years_control_remaining * 0.3  -- Signed FAs ~30% surplus (team-friendly if any)
        ELSE
            0.0  -- Free agents (unsigned) have no surplus years
    END as surplus_years,

    -- Notes/Flags
    CASE
        WHEN years_control_remaining >= 5 AND control_class = 'pre_arbitration'
            THEN 'Elite asset: Long control + pre-arb (league minimum salary for years)'
        WHEN years_control_remaining >= 3 AND control_class = 'pre_arbitration'
            THEN 'Premium asset: Multi-year pre-arb control'
        WHEN years_control_remaining >= 2 AND control_class = 'arbitration_eligible'
            THEN 'Strong asset: Arb-eligible with control'
        WHEN years_control_remaining = 1
            THEN 'Rental candidate: 1 year remaining (contenders only)'
        WHEN years_control_remaining < 1
            THEN 'Expiring contract: Pure rental (limited trade value)'
        ELSE 'Standard control'
    END as control_notes

FROM team_control_calculations
ORDER BY
    years_control_remaining DESC,
    CASE
        WHEN control_class = 'pre_arbitration' THEN 1
        WHEN control_class = 'arbitration_eligible' THEN 2
        WHEN control_class = 'signed_free_agent' THEN 3
        ELSE 4
    END
