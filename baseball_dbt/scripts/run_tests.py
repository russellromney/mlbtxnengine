"""
Run positional flexibility tests and display results
"""
import sqlite3
import pandas as pd
from pathlib import Path

DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"

def run_test_query(query, description):
    """Run a test query and display results"""
    print(f"\n{'='*80}")
    print(f"{description}")
    print(f"{'='*80}")

    conn = sqlite3.connect(DB_PATH)
    try:
        df = pd.read_sql_query(query, conn)
        print(df.to_string(index=False))
        return df
    except Exception as e:
        print(f"Error: {e}")
        return None
    finally:
        conn.close()

def main():
    print("\n" + "="*80)
    print("POSITIONAL FLEXIBILITY TESTING FRAMEWORK")
    print("="*80)

    # Test 1: Check fielding data
    run_test_query("""
        SELECT
            COUNT(*) as total_records,
            COUNT(DISTINCT player_name) as unique_players,
            MIN(season) as earliest_season,
            MAX(season) as latest_season,
            COUNT(DISTINCT position) as positions
        FROM raw_fielding_stats
    """, "1. FIELDING DATA CHECK")

    # Test 2: Sample multi-position players from fielding data
    run_test_query("""
        WITH player_positions AS (
            SELECT
                player_name,
                COUNT(DISTINCT position) as positions_count,
                GROUP_CONCAT(DISTINCT position) as positions,
                SUM(CASE WHEN season >= 2024 THEN games ELSE 0 END) as recent_games
            FROM raw_fielding_stats
            WHERE season >= 2022
            GROUP BY player_name
            HAVING positions_count >= 2
        )
        SELECT * FROM player_positions
        WHERE recent_games >= 50
        ORDER BY positions_count DESC, recent_games DESC
        LIMIT 15
    """, "2. MULTI-POSITION PLAYERS (Recent 50+ games)")

    # Test 3: Check if defensive competency table exists
    run_test_query("""
        SELECT name FROM sqlite_master
        WHERE type='table' AND name LIKE '%defensive%'
    """, "3. DEFENSIVE COMPETENCY TABLES")

    # Test 4: Check if flexibility tables exist
    run_test_query("""
        SELECT name FROM sqlite_master
        WHERE type='table' AND (name LIKE '%flex%' OR name LIKE '%position%')
        ORDER BY name
    """, "4. FLEXIBILITY TABLES")

    # Test 5: Known players validation
    run_test_query("""
        SELECT
            player_name,
            position,
            SUM(CASE WHEN season >= 2024 THEN games ELSE 0 END) as games_2024_25,
            ROUND(AVG(CASE
                WHEN oaa IS NOT NULL THEN oaa * 0.4 + drs * 0.3 + uzr * 0.3
                ELSE drs * 0.5 + uzr * 0.5
            END), 2) as avg_composite_score
        FROM raw_fielding_stats
        WHERE player_name IN ('Mookie Betts', 'Jazz Chisholm Jr.', 'Cody Bellinger', 'Kyle Tucker')
          AND season >= 2023
        GROUP BY player_name, position
        ORDER BY player_name, games_2024_25 DESC
    """, "5. KNOWN PLAYERS - Position History")

    print("\n" + "="*80)
    print("NEXT STEPS:")
    print("="*80)
    print("To build and test the complete pipeline, run:")
    print("  1. Build core models: dbt run --select core_defensive_competency")
    print("  2. Build flexibility models: dbt run --select core_positional_flexibility_v4")
    print("  3. Build dollar models: dbt run --select core_positional_flexibility_dollars")
    print("  4. Run test suite: SELECT * FROM test_suite_summary;")
    print("="*80 + "\n")

if __name__ == "__main__":
    main()
