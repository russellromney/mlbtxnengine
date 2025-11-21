"""
Load FanGraphs depth chart/roster data into raw_fg_rosters table.

This script reads JSON files fetched from the FanGraphs RosterResource API
and loads them into SQLite for dbt processing.
"""

import sqlite3
import json
from pathlib import Path
from datetime import datetime

DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"
DATA_DIR = Path(__file__).parent.parent.parent / "data" / "raw" / "fg_rosters"


def load_fg_rosters():
    """Load FanGraphs roster/depth chart data from JSON files."""

    print("Loading FanGraphs roster data into database...")
    print("=" * 80)

    conn = sqlite3.connect(DB_PATH)
    created_at = datetime.now().isoformat()

    # Drop and recreate table
    print("Dropping existing raw_fg_rosters table...")
    conn.execute("DROP TABLE IF EXISTS raw_fg_rosters")

    create_table_sql = """
    CREATE TABLE raw_fg_rosters (
        -- Identifiers
        playerid INTEGER,
        mlbamid INTEGER,
        player_name TEXT,
        teamid INTEGER,
        team_code TEXT,

        -- Depth Chart Info
        role INTEGER,              -- 1 = starter, 2 = backup, etc.
        position TEXT,             -- Primary position in depth chart
        type TEXT,                 -- mlb-sl (MLB), aaa-sl (AAA), etc.
        platoon TEXT,              -- Platoon designation

        -- Roster Mechanics
        roster40 TEXT,             -- Y/N on 40-man roster
        options TEXT,              -- Option years remaining
        servicetime REAL,          -- Years of service time
        acquired TEXT,             -- How player was acquired
        acquiredcode TEXT,         -- Acquisition code

        -- Biographical
        age REAL,
        jnum TEXT,                 -- Jersey number
        bats TEXT,                 -- L/R/S
        throws TEXT,               -- L/R
        drafted_year INTEGER,
        draft_round INTEGER,
        draft_pick INTEGER,
        school TEXT,
        country TEXT,
        originalteam TEXT,

        -- Injury Tracking
        injurynotes TEXT,
        injurydate TEXT,

        -- 2025 Projections (Steamer)
        proj_PT REAL,              -- Projected plate appearances/innings
        proj_WAR REAL,
        proj_bat_K_pct REAL,
        proj_bat_BB_pct REAL,
        proj_bat_HR INTEGER,
        proj_bat_SB INTEGER,
        proj_bat_AVG REAL,
        proj_bat_OBP REAL,
        proj_bat_SLG REAL,
        proj_bat_wRC_plus REAL,

        -- 2024 Actual Performance
        actual_PT REAL,
        actual_WAR REAL,
        actual_bat_K_pct REAL,
        actual_bat_BB_pct REAL,
        actual_bat_HR INTEGER,
        actual_bat_SB INTEGER,
        actual_bat_AVG REAL,
        actual_bat_OBP REAL,
        actual_bat_SLG REAL,
        actual_bat_wRC_plus REAL,
        actual_bat_PA INTEGER,

        -- Contact Quality (Statcast)
        actual_bat_Events INTEGER,
        actual_bat_EV REAL,        -- Exit velocity
        actual_bat_Barrel_pct REAL,
        actual_bat_HardHit_pct REAL,

        -- Metadata
        season INTEGER,
        loaddate TEXT,
        created_at TEXT,

        PRIMARY KEY (playerid, teamid, season)
    )
    """
    conn.execute(create_table_sql)
    print("✓ Created raw_fg_rosters table")

    # Find all team roster JSON files
    json_files = sorted(DATA_DIR.glob("team_*_roster.json"))

    if not json_files:
        print(f"\n✗ No JSON files found in {DATA_DIR}")
        print("   Run scripts/fetch/fetch_fg_depth_charts.py first")
        conn.close()
        return

    print(f"\nFound {len(json_files)} team roster files")

    total_players = 0

    for json_file in json_files:
        print(f"\nLoading {json_file.name}...")

        with open(json_file, 'r') as f:
            roster_data = json.load(f)

        if not roster_data:
            print(f"  ⚠️  Empty roster data, skipping")
            continue

        # Process each player
        players_inserted = 0

        for player in roster_data:
            # Extract fields (handle missing values gracefully)
            row = {
                # Identifiers
                'playerid': player.get('playerid'),
                'mlbamid': player.get('mlbamid'),
                'player_name': player.get('player'),
                'teamid': player.get('teamid'),
                'team_code': player.get('dbTeam'),

                # Depth Chart
                'role': player.get('role'),
                'position': player.get('position'),
                'type': player.get('type'),
                'platoon': player.get('platoon'),

                # Roster Mechanics
                'roster40': player.get('roster40'),
                'options': player.get('options'),
                'servicetime': player.get('servicetime'),
                'acquired': player.get('acquired'),
                'acquiredcode': player.get('acquiredcode'),

                # Biographical
                'age': player.get('age'),
                'jnum': player.get('jnum'),
                'bats': player.get('bats'),
                'throws': player.get('throws'),
                'drafted_year': player.get('draftyear'),
                'draft_round': player.get('draftround'),
                'draft_pick': player.get('draftpick'),
                'school': player.get('school'),
                'country': player.get('country'),
                'originalteam': player.get('originalteam'),

                # Injury
                'injurynotes': player.get('injurynotes'),
                'injurydate': player.get('injurydate'),

                # 2025 Projections
                'proj_PT': player.get('proj_PT'),
                'proj_WAR': player.get('proj_WAR'),
                'proj_bat_K_pct': player.get('proj_bat_K%'),
                'proj_bat_BB_pct': player.get('proj_bat_BB%'),
                'proj_bat_HR': player.get('proj_bat_HR'),
                'proj_bat_SB': player.get('proj_bat_SB'),
                'proj_bat_AVG': player.get('proj_bat_AVG'),
                'proj_bat_OBP': player.get('proj_bat_OBP'),
                'proj_bat_SLG': player.get('proj_bat_SLG'),
                'proj_bat_wRC_plus': player.get('proj_bat_wRC+'),

                # 2024 Actual
                'actual_PT': player.get('actual_PT'),
                'actual_WAR': player.get('actual_WAR'),
                'actual_bat_K_pct': player.get('actual_bat_K%'),
                'actual_bat_BB_pct': player.get('actual_bat_BB%'),
                'actual_bat_HR': player.get('actual_bat_HR'),
                'actual_bat_SB': player.get('actual_bat_SB'),
                'actual_bat_AVG': player.get('actual_bat_AVG'),
                'actual_bat_OBP': player.get('actual_bat_OBP'),
                'actual_bat_SLG': player.get('actual_bat_SLG'),
                'actual_bat_wRC_plus': player.get('actual_bat_wRC+'),
                'actual_bat_PA': player.get('actual_bat_PA'),

                # Contact Quality
                'actual_bat_Events': player.get('actual_bat_Events'),
                'actual_bat_EV': player.get('actual_bat_EV'),
                'actual_bat_Barrel_pct': player.get('actual_bat_Barrel%'),
                'actual_bat_HardHit_pct': player.get('actual_bat_HardHit%'),

                # Metadata
                'season': player.get('season', 2025),
                'loaddate': player.get('loaddate'),
                'created_at': created_at
            }

            # Insert row
            placeholders = ', '.join(['?' for _ in row])
            columns = ', '.join(row.keys())
            sql = f"INSERT OR REPLACE INTO raw_fg_rosters ({columns}) VALUES ({placeholders})"

            try:
                conn.execute(sql, list(row.values()))
                players_inserted += 1
            except sqlite3.Error as e:
                print(f"  ✗ Error inserting player {player.get('player')}: {e}")

        total_players += players_inserted
        print(f"  ✓ Inserted {players_inserted} players")

    conn.commit()
    conn.close()

    print("\n" + "=" * 80)
    print(f"✓ Total players loaded: {total_players}")
    print("✓ Data ready for dbt transformation")
    print("\nNext steps:")
    print("  1. Run: make build")
    print("  2. Or: uv run dbt run -m stg_fg_rosters")


if __name__ == "__main__":
    load_fg_rosters()
