-- Standardize team codes across all data sources
-- Maps various team abbreviations to official MLB codes
{{ config(materialized='view') }}

-- AL East
SELECT 'BAL' as team_code, 'BAL' as official_code, 'Baltimore Orioles' as team_name, 'AL East' as division, 'AL' as league
UNION ALL SELECT 'BOS', 'BOS', 'Boston Red Sox', 'AL East', 'AL'
UNION ALL SELECT 'NYY', 'NYY', 'New York Yankees', 'AL East', 'AL'
UNION ALL SELECT 'TBR', 'TBR', 'Tampa Bay Rays', 'AL East', 'AL'
UNION ALL SELECT 'TB', 'TBR', 'Tampa Bay Rays', 'AL East', 'AL'  -- FanGraphs variant
UNION ALL SELECT 'TOR', 'TOR', 'Toronto Blue Jays', 'AL East', 'AL'

-- AL Central
UNION ALL SELECT 'CHW', 'CHW', 'Chicago White Sox', 'AL Central', 'AL'
UNION ALL SELECT 'CLE', 'CLE', 'Cleveland Guardians', 'AL Central', 'AL'
UNION ALL SELECT 'DET', 'DET', 'Detroit Tigers', 'AL Central', 'AL'
UNION ALL SELECT 'KCR', 'KCR', 'Kansas City Royals', 'AL Central', 'AL'
UNION ALL SELECT 'KC', 'KCR', 'Kansas City Royals', 'AL Central', 'AL'  -- FanGraphs variant
UNION ALL SELECT 'MIN', 'MIN', 'Minnesota Twins', 'AL Central', 'AL'

-- AL West
UNION ALL SELECT 'HOU', 'HOU', 'Houston Astros', 'AL West', 'AL'
UNION ALL SELECT 'LAA', 'LAA', 'Los Angeles Angels', 'AL West', 'AL'
UNION ALL SELECT 'OAK', 'OAK', 'Oakland Athletics', 'AL West', 'AL'
UNION ALL SELECT 'ATH', 'OAK', 'Oakland Athletics', 'AL West', 'AL'  -- Old variant
UNION ALL SELECT 'SEA', 'SEA', 'Seattle Mariners', 'AL West', 'AL'
UNION ALL SELECT 'TEX', 'TEX', 'Texas Rangers', 'AL West', 'AL'

-- NL East
UNION ALL SELECT 'ATL', 'ATL', 'Atlanta Braves', 'NL East', 'NL'
UNION ALL SELECT 'MIA', 'MIA', 'Miami Marlins', 'NL East', 'NL'
UNION ALL SELECT 'NYM', 'NYM', 'New York Mets', 'NL East', 'NL'
UNION ALL SELECT 'PHI', 'PHI', 'Philadelphia Phillies', 'NL East', 'NL'
UNION ALL SELECT 'WSN', 'WSN', 'Washington Nationals', 'NL East', 'NL'
UNION ALL SELECT 'WSH', 'WSN', 'Washington Nationals', 'NL East', 'NL'  -- FanGraphs variant

-- NL Central
UNION ALL SELECT 'CHC', 'CHC', 'Chicago Cubs', 'NL Central', 'NL'
UNION ALL SELECT 'CIN', 'CIN', 'Cincinnati Reds', 'NL Central', 'NL'
UNION ALL SELECT 'MIL', 'MIL', 'Milwaukee Brewers', 'NL Central', 'NL'
UNION ALL SELECT 'PIT', 'PIT', 'Pittsburgh Pirates', 'NL Central', 'NL'
UNION ALL SELECT 'STL', 'STL', 'St. Louis Cardinals', 'NL Central', 'NL'
UNION ALL SELECT 'StL', 'STL', 'St. Louis Cardinals', 'NL Central', 'NL'  -- Typo variant

-- NL West
UNION ALL SELECT 'ARI', 'ARI', 'Arizona Diamondbacks', 'NL West', 'NL'
UNION ALL SELECT 'COL', 'COL', 'Colorado Rockies', 'NL West', 'NL'
UNION ALL SELECT 'LAD', 'LAD', 'Los Angeles Dodgers', 'NL West', 'NL'
UNION ALL SELECT 'SDP', 'SDP', 'San Diego Padres', 'NL West', 'NL'
UNION ALL SELECT 'SD', 'SDP', 'San Diego Padres', 'NL West', 'NL'  -- FanGraphs variant
UNION ALL SELECT 'SFG', 'SFG', 'San Francisco Giants', 'NL West', 'NL'
UNION ALL SELECT 'SF', 'SFG', 'San Francisco Giants', 'NL West', 'NL'  -- FanGraphs variant

-- Free Agents
UNION ALL SELECT 'FA', 'FA', 'Free Agent', NULL, NULL
