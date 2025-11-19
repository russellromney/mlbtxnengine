-- Team-level WAR projections and rankings

{{ config(materialized='table') }}

WITH team_war AS (
    SELECT
        team,
        player_type,
        COUNT(*) AS player_count,
        SUM(war) AS total_war,
        AVG(war) AS avg_war,
        SUM(CASE WHEN war >= 3 THEN 1 ELSE 0 END) AS star_players,
        SUM(CASE WHEN war >= 2 THEN 1 ELSE 0 END) AS quality_players
    FROM {{ ref('players_current_projections') }}
    WHERE team != 'FA'
    GROUP BY team, player_type
)

SELECT
    team,
    player_type,
    player_count,
    ROUND(total_war, 2) AS total_war,
    ROUND(avg_war, 2) AS avg_war,
    star_players,
    quality_players,
    RANK() OVER (PARTITION BY player_type ORDER BY total_war DESC) AS war_rank
FROM team_war
ORDER BY player_type, total_war DESC
