-- Park Factors (offensive/defensive environment by ballpark)
--
-- Park factors quantify how much a ballpark helps/hurts specific outcomes
-- Indexed to 100 (neutral). >100 favors outcome, <100 suppresses it.
--
-- Why this matters for trade valuation:
-- - Players in Coors (high altitude, hitter-friendly) get inflated stats
-- - Players in Oracle Park (pitcher-friendly) get suppressed stats
-- - Need to adjust to "neutral park" talent level for fair comparison
--
-- Key insights:
-- - Power hitters: HR park factor matters most (Coors +7%, Oracle -10%)
-- - Contact hitters: Basic/1B/2B factors matter (high-average vs power)
-- - Pitchers: FIP park factor (opponent quality/environment)
--
-- Approach:
-- - 2-year rolling average for stability
-- - Calculate for every year, join to appropriate window based on projection_year
-- - Focus on Basic (overall) and HR (power) for hitters
-- - FIP for pitchers
--
-- Structure:
-- - projection_year: Year being projected (e.g., 2026)
-- - Uses 2-year window ending the year before projection (e.g., 2024-2025 for 2026 projection)
--
-- Examples:
-- - Rockies (Coors): 113 Basic, 107 HR → hitters inflated ~10%
-- - Marlins (loanDepot): 92 Basic, 90 HR → hitters suppressed ~10%
-- - Giants (Oracle): 94 Basic, 92 HR → pitcher park, hitter stats depressed

{{ config(materialized='table') }}

WITH team_name_mapping AS (
    -- Map FanGraphs park factors team names to 3-letter codes used in player data
    SELECT 'Angels' as team_name, 'LAA' as team_code UNION ALL
    SELECT 'Astros', 'HOU' UNION ALL
    SELECT 'Athletics', 'OAK' UNION ALL
    SELECT 'Blue Jays', 'TOR' UNION ALL
    SELECT 'Braves', 'ATL' UNION ALL
    SELECT 'Brewers', 'MIL' UNION ALL
    SELECT 'Cardinals', 'STL' UNION ALL
    SELECT 'Cleveland', 'CLE' UNION ALL  -- Was "Indians" before 2022
    SELECT 'Cubs', 'CHC' UNION ALL
    SELECT 'Diamondbacks', 'ARI' UNION ALL
    SELECT 'Dodgers', 'LAD' UNION ALL
    SELECT 'Giants', 'SFG' UNION ALL
    SELECT 'Guardians', 'CLE' UNION ALL  -- New name as of 2022
    SELECT 'Mariners', 'SEA' UNION ALL
    SELECT 'Marlins', 'MIA' UNION ALL
    SELECT 'Mets', 'NYM' UNION ALL
    SELECT 'Nationals', 'WSN' UNION ALL
    SELECT 'Orioles', 'BAL' UNION ALL
    SELECT 'Padres', 'SDP' UNION ALL
    SELECT 'Phillies', 'PHI' UNION ALL
    SELECT 'Pirates', 'PIT' UNION ALL
    SELECT 'Rangers', 'TEX' UNION ALL
    SELECT 'Rays', 'TBR' UNION ALL
    SELECT 'Red Sox', 'BOS' UNION ALL
    SELECT 'Reds', 'CIN' UNION ALL
    SELECT 'Rockies', 'COL' UNION ALL
    SELECT 'Royals', 'KCR' UNION ALL
    SELECT 'Tigers', 'DET' UNION ALL
    SELECT 'Twins', 'MIN' UNION ALL
    SELECT 'White Sox', 'CHW' UNION ALL
    SELECT 'Yankees', 'NYY'
),

-- Get all available seasons to calculate rolling 2-year averages
all_seasons AS (
    SELECT DISTINCT Season
    FROM raw_park_factors
    ORDER BY Season
),

-- Calculate 2-year rolling averages for every possible window
park_factors_rolling AS (
    SELECT
        pf1.Team,
        pf1.Season as year1,
        pf2.Season as year2,
        pf2.Season + 1 as projection_year,  -- The year we're projecting FOR

        -- Overall offensive environment (2-year average)
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.Basic_5yr END) as basic_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf."3yr" END) as three_yr_factor,

        -- Event-specific factors (hitters)
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf."1B" END) as single_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf."2B" END) as double_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf."3B" END) as triple_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.HR END) as hr_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.SO END) as strikeout_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.BB END) as walk_factor,

        -- Batted ball type factors
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.GB END) as groundball_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.FB END) as flyball_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.LD END) as linedrive_factor,
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.IFFB END) as infield_flyball_factor,

        -- Pitcher environment
        AVG(CASE WHEN pf.Season IN (pf1.Season, pf2.Season) THEN pf.FIP END) as fip_factor

    FROM raw_park_factors pf1
    CROSS JOIN all_seasons s
    INNER JOIN raw_park_factors pf2
        ON pf1.Team = pf2.Team
        AND pf2.Season = pf1.Season + 1  -- Consecutive years
        AND s.Season = pf2.Season  -- Join to ensure we have data for year2
    INNER JOIN raw_park_factors pf
        ON pf.Team = pf1.Team
        AND pf.Season IN (pf1.Season, pf2.Season)
    GROUP BY pf1.Team, pf1.Season, pf2.Season
)

SELECT
    tm.team_code,
    pfr.Team as team_name,
    pfr.projection_year,

    -- Overall environment factors
    basic_factor,
    three_yr_factor,

    -- Hitter-specific factors
    single_factor,
    double_factor,
    triple_factor,
    hr_factor,
    strikeout_factor,
    walk_factor,

    -- Batted ball factors
    groundball_factor,
    flyball_factor,
    linedrive_factor,
    infield_flyball_factor,

    -- Pitcher factor
    fip_factor,

    -- Park tier classification (hitter-friendliness)
    CASE
        WHEN basic_factor >= 105 THEN 'extreme_hitters_park'  -- Coors
        WHEN basic_factor >= 102 THEN 'hitters_park'           -- Great American, Fenway
        WHEN basic_factor >= 98 THEN 'neutral_park'            -- Most parks
        WHEN basic_factor >= 95 THEN 'pitchers_park'           -- Citi Field, T-Mobile
        ELSE 'extreme_pitchers_park'                            -- Oracle Park, Marlins Park
    END as park_tier,

    -- Park type (power vs contact)
    CASE
        WHEN hr_factor >= 105 THEN 'power_park'                -- Favors HRs (Yankee Stadium RF)
        WHEN hr_factor <= 95 THEN 'contact_park'               -- Suppresses HRs (Oracle, Marlins)
        ELSE 'balanced_park'                                    -- Neutral
    END as park_type,

    -- Hitter adjustment multiplier
    -- How much to adjust hitter value based on park environment
    -- Formula: (100 / park_factor) = neutral adjustment
    -- Example: Coors (113) → 100/113 = 0.885 (deflate stats by 11.5%)
    -- Example: Oracle (94) → 100/94 = 1.064 (inflate stats by 6.4%)
    ROUND((100.0 / basic_factor), 3) as hitter_park_adjustment,

    -- HR adjustment (for power hitters)
    ROUND((100.0 / hr_factor), 3) as hr_park_adjustment,

    -- Pitcher adjustment
    ROUND((100.0 / fip_factor), 3) as pitcher_park_adjustment,

    -- Extreme park flags
    CASE WHEN basic_factor >= 105 OR basic_factor <= 95 THEN 1 ELSE 0 END as is_extreme_park,
    CASE WHEN hr_factor >= 105 OR hr_factor <= 95 THEN 1 ELSE 0 END as is_extreme_hr_park

FROM park_factors_rolling pfr
LEFT JOIN team_name_mapping tm
    ON pfr.Team = tm.team_name
ORDER BY projection_year DESC, basic_factor DESC
