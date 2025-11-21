-- Comparable market pricing ($/WAR rates from recent free agent contracts)
--
-- Establishes market rates for different player tiers based on recent FA contracts
-- Joins contract AAV with pre-signing performance (2-year WAR avg before contract year)
--
-- Key approach:
-- - Focus on recent contracts (2020+) for current market rates
-- - Use 2-year pre-contract WAR average (stability + recency)
-- - Calculate $/WAR for different tiers (superstar, star, solid, average)
-- - Segment by position (hitting vs pitching market rates differ)
--
-- Why this matters:
-- - Real market data > theoretical models (actual GMs paying real money)
-- - Position-specific: Pitchers command different $/WAR than hitters
-- - Tier-based: Superstars get premium, replacement-level gets discount
-- - Contract structure: Length affects AAV (longer = lower AAV, more security)

{{ config(materialized='table') }}

WITH recent_contracts AS (
    SELECT
        playerid,
        mlbamid,
        player_name,
        team_code,
        start_season,
        age,
        years_total,
        aav,
        contract_total,
        contract_type

    FROM raw_contracts
    WHERE start_season >= 2020  -- Focus on recent contracts (current market rates)
      AND aav > 1000000  -- Filter out minor league / non-guaranteed deals
      AND years_total >= 1  -- Valid multi-year or 1-year deals
),

-- Get player performance in 2 years BEFORE contract signing
pre_contract_performance AS (
    SELECT
        c.playerid,
        c.player_name,
        c.start_season,
        c.age,
        c.years_total,
        c.aav,
        c.contract_total,

        -- 2-year WAR average before contract (year-1 and year-2 before signing)
        AVG(h.war) as war_2yr_pre_contract,
        MAX(h.war) as peak_war_pre_contract,
        COUNT(DISTINCT h.season) as seasons_pre_contract,

        -- Position from most recent season
        'hitter' as player_type

    FROM recent_contracts c
    LEFT JOIN raw_historical_batting h
        ON c.player_name = h.player_name
        AND h.season BETWEEN (c.start_season - 3) AND (c.start_season - 1)  -- 2-3 years before signing
        AND h.pa >= 200  -- Minimum playing time filter

    GROUP BY c.playerid, c.player_name, c.start_season, c.age, c.years_total, c.aav, c.contract_total
    HAVING seasons_pre_contract >= 1  -- Must have at least 1 year of pre-contract data

    UNION ALL

    -- Pitcher contracts
    SELECT
        c.playerid,
        c.player_name,
        c.start_season,
        c.age,
        c.years_total,
        c.aav,
        c.contract_total,

        AVG(p.war) as war_2yr_pre_contract,
        MAX(p.war) as peak_war_pre_contract,
        COUNT(DISTINCT p.season) as seasons_pre_contract,

        'pitcher' as player_type

    FROM recent_contracts c
    LEFT JOIN raw_historical_pitching p
        ON c.player_name = p.player_name
        AND p.season BETWEEN (c.start_season - 3) AND (c.start_season - 1)
        AND p.ip >= 50  -- Minimum innings filter

    GROUP BY c.playerid, c.player_name, c.start_season, c.age, c.years_total, c.aav, c.contract_total
    HAVING seasons_pre_contract >= 1
),

market_rates AS (
    SELECT
        playerid,
        player_name,
        start_season as contract_year,
        age as age_at_signing,
        player_type,

        -- Contract details
        years_total as contract_length,
        ROUND(aav) as aav,
        ROUND(contract_total) as contract_total,

        -- Performance metrics
        ROUND(war_2yr_pre_contract, 1) as war_2yr_pre_contract,
        ROUND(peak_war_pre_contract, 1) as peak_war_pre_contract,

        -- $/WAR calculation (AAV per WAR in years before signing)
        CASE
            WHEN war_2yr_pre_contract > 0.5 THEN ROUND(aav / war_2yr_pre_contract)
            ELSE NULL  -- Can't calculate $/WAR for replacement-level players
        END as dollars_per_war,

        -- WAR tier (market segments differently)
        CASE
            WHEN war_2yr_pre_contract >= 6.0 THEN 'superstar'     -- 6+ WAR/yr
            WHEN war_2yr_pre_contract >= 4.0 THEN 'star'          -- 4-6 WAR/yr
            WHEN war_2yr_pre_contract >= 2.5 THEN 'above_avg'     -- 2.5-4 WAR/yr
            WHEN war_2yr_pre_contract >= 1.5 THEN 'solid'         -- 1.5-2.5 WAR/yr
            WHEN war_2yr_pre_contract >= 0.5 THEN 'replacement'   -- 0.5-1.5 WAR/yr
            ELSE 'below_replacement'
        END as war_tier,

        -- Age tier (affects market value)
        CASE
            WHEN age < 27 THEN 'prime_entry'      -- Entering prime (premium)
            WHEN age < 30 THEN 'prime'            -- Peak years
            WHEN age < 33 THEN 'late_prime'       -- Late prime (slight discount)
            WHEN age < 36 THEN 'decline'          -- Decline phase (discount)
            ELSE 'late_career'                     -- Late career (heavy discount)
        END as age_tier,

        -- Contract length tier
        CASE
            WHEN years_total >= 10 THEN 'mega_deal'      -- 10+ years
            WHEN years_total >= 6 THEN 'long_term'       -- 6-9 years
            WHEN years_total >= 3 THEN 'medium_term'     -- 3-5 years
            ELSE 'short_term'                             -- 1-2 years
        END as contract_length_tier

    FROM pre_contract_performance
    WHERE war_2yr_pre_contract IS NOT NULL  -- Must have pre-contract WAR data
)

SELECT
    playerid,
    player_name,
    contract_year,
    age_at_signing,
    player_type,
    contract_length,
    contract_length_tier,
    aav,
    contract_total,
    war_2yr_pre_contract,
    peak_war_pre_contract,
    dollars_per_war,
    war_tier,
    age_tier,

    -- Market comp signal (for valuation comparisons)
    CASE
        WHEN dollars_per_war <= 6000000 THEN 'value_deal'        -- <$6M/WAR (bargain)
        WHEN dollars_per_war <= 9000000 THEN 'market_rate'       -- $6-9M/WAR (market)
        WHEN dollars_per_war <= 12000000 THEN 'premium'          -- $9-12M/WAR (premium)
        ELSE 'overpay'                                            -- >$12M/WAR (overpay)
    END as market_comp_signal

FROM market_rates
WHERE dollars_per_war IS NOT NULL  -- Must have valid $/WAR calculation
ORDER BY contract_year DESC, aav DESC
