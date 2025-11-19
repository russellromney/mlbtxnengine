"""
Load prospect rankings into SQLite database.
"""

import sqlite3
import json
from pathlib import Path
from datetime import datetime


def load_prospects(db_path: str, prospects_file: Path):
    """Load prospect data into database."""

    conn = sqlite3.connect(db_path)

    # Create prospects table
    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_prospect_rankings (
            prospect_id INTEGER,
            mlbam_id INTEGER,
            player_name TEXT,
            rank INTEGER,
            team_code TEXT,
            team_name TEXT,
            position TEXT,
            year INTEGER,
            source TEXT,
            hit_grade REAL,
            power_grade REAL,
            run_grade REAL,
            field_grade REAL,
            arm_grade REAL,
            overall_grade REAL,
            eta TEXT,
            school TEXT,
            is_drafted INTEGER,
            birth_date TEXT,
            height TEXT,
            weight INTEGER,
            bats TEXT,
            throws TEXT,
            created_at TEXT,
            PRIMARY KEY (prospect_id, year, source)
        )
    """)

    # Clear existing data
    conn.execute("DELETE FROM raw_prospect_rankings")

    # Load JSON
    with open(prospects_file) as f:
        prospects = json.load(f)

    # Add timestamp
    for prospect in prospects:
        prospect['created_at'] = datetime.now().isoformat()

    # Insert data
    placeholders = ','.join(['?' for _ in range(24)])

    for prospect in prospects:
        values = (
            prospect.get('prospect_id'),
            prospect.get('mlbam_id'),
            prospect.get('player_name'),
            prospect.get('rank'),
            prospect.get('team_code'),
            prospect.get('team_name'),
            prospect.get('position'),
            prospect.get('year'),
            prospect.get('source'),
            prospect.get('hit_grade'),
            prospect.get('power_grade'),
            prospect.get('run_grade'),
            prospect.get('field_grade'),
            prospect.get('arm_grade'),
            prospect.get('overall_grade'),
            prospect.get('eta'),
            prospect.get('school'),
            prospect.get('is_drafted'),
            prospect.get('birth_date'),
            prospect.get('height'),
            prospect.get('weight'),
            prospect.get('bats'),
            prospect.get('throws'),
            prospect.get('created_at')
        )

        try:
            conn.execute(f"INSERT INTO raw_prospect_rankings VALUES ({placeholders})", values)
        except Exception as e:
            print(f"Error inserting {prospect.get('player_name')}: {e}")

    conn.commit()

    # Show summary
    count = conn.execute("SELECT COUNT(*) FROM raw_prospect_rankings").fetchone()[0]
    print(f"\n✓ Loaded {count} prospect records into database")

    # Show year breakdown
    print("\nYear breakdown:")
    year_counts = conn.execute("""
        SELECT year, COUNT(*) as count
        FROM raw_prospect_rankings
        GROUP BY year
        ORDER BY year DESC
    """).fetchall()

    for year, count in year_counts:
        print(f"  {year}: {count:4} prospects")

    # Show top 10 prospects by year (2020-2024)
    print("\nTop prospects 2020-2024:")
    top_prospects = conn.execute("""
        SELECT
            year,
            rank,
            player_name,
            team_code,
            position
        FROM raw_prospect_rankings
        WHERE year >= 2020
          AND rank <= 10
        ORDER BY year DESC, rank
    """).fetchall()

    for year, rank, name, team, pos in top_prospects:
        print(f"  {year} #{rank:2}: {name:25} {team or 'N/A':4} {pos or 'N/A':3}")

    # Show Mariners prospects (top 100)
    print("\nMariners top 100 prospects (all years):")
    mariners = conn.execute("""
        SELECT
            year,
            rank,
            player_name,
            position
        FROM raw_prospect_rankings
        WHERE team_code = 'SEA'
          AND rank IS NOT NULL
          AND rank <= 100
        ORDER BY year DESC, rank
        LIMIT 20
    """).fetchall()

    if mariners:
        for year, rank, name, pos in mariners:
            print(f"  {year} #{rank:3}: {name:25} {pos or 'N/A':3}")
    else:
        print("  (No Mariners in top 100)")

    # Current Mariners players who were former prospects
    print("\nCurrent Mariners who were top prospects:")
    current_mariners_prospects = conn.execute("""
        SELECT
            p.player_name,
            MIN(p.rank) as best_rank,
            MIN(p.year) as first_ranked,
            MAX(p.year) as last_ranked
        FROM raw_prospect_rankings p
        WHERE p.player_name IN (
            SELECT DISTINCT player_name
            FROM raw_contracts
            WHERE team_code = 'SEA'
        )
        AND p.rank <= 100
        GROUP BY p.player_name
        ORDER BY MIN(p.rank)
    """).fetchall()

    for name, best_rank, first_year, last_year in current_mariners_prospects[:10]:
        print(f"  {name:25} Best: #{best_rank:3}  Years: {first_year}-{last_year}")

    conn.close()


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("Prospect Data Loader")
    print("=" * 80)

    project_root = Path(__file__).parent.parent.parent
    db_path = project_root / 'baseball.db'
    prospects_file = project_root / 'data' / 'raw' / 'prospects' / 'mlb_prospects_2015_2024.json'

    if not prospects_file.exists():
        print(f"Error: {prospects_file} not found")
        print("Run: uv run python scripts/fetch/fetch_prospects.py")
        return

    load_prospects(str(db_path), prospects_file)

    print("\n" + "=" * 80)
    print("Next: Build dbt models for prospect upside")
    print("=" * 80)


if __name__ == "__main__":
    main()
