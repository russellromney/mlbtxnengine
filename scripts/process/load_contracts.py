"""
Load contract data into SQLite database.
"""

import sqlite3
import json
from pathlib import Path
from datetime import datetime


def load_contracts(db_path: str, contracts_file: Path):
    """Load contract data into database."""

    conn = sqlite3.connect(db_path)

    # Create contracts table
    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_contracts (
            player_id TEXT,
            mlbam_id INTEGER,
            player_name TEXT,
            team_code TEXT,
            season INTEGER,
            contract_type TEXT,
            years_total INTEGER,
            contract_total INTEGER,
            aav REAL,
            start_season INTEGER,
            end_season INTEGER,
            salary_2026 REAL,
            salary_type TEXT,
            has_club_option INTEGER,
            has_player_option INTEGER,
            has_vesting_option INTEGER,
            is_free_agent INTEGER,
            age REAL,
            service_time TEXT,
            created_at TEXT,
            PRIMARY KEY (player_id, team_code, season)
        )
    """)

    # Clear existing data
    conn.execute("DELETE FROM raw_contracts")

    # Load JSON
    with open(contracts_file) as f:
        contracts = json.load(f)

    # Add timestamp
    for contract in contracts:
        contract['created_at'] = datetime.now().isoformat()

    # Insert data
    placeholders = ','.join(['?' for _ in range(20)])

    for contract in contracts:
        values = (
            contract.get('player_id'),
            contract.get('mlbam_id'),
            contract.get('player_name'),
            contract.get('team_code'),
            contract.get('season'),
            contract.get('contract_type'),
            contract.get('years_total'),
            contract.get('contract_total'),
            contract.get('aav'),
            contract.get('start_season'),
            contract.get('end_season'),
            contract.get('salary_2026'),
            contract.get('salary_type'),
            contract.get('has_club_option'),
            contract.get('has_player_option'),
            contract.get('has_vesting_option'),
            contract.get('is_free_agent'),
            contract.get('age'),
            contract.get('service_time'),
            contract.get('created_at')
        )

        try:
            conn.execute(f"INSERT INTO raw_contracts VALUES ({placeholders})", values)
        except Exception as e:
            print(f"Error inserting {contract.get('player_name')}: {e}")

    conn.commit()

    # Show summary
    count = conn.execute("SELECT COUNT(*) FROM raw_contracts").fetchone()[0]
    print(f"\n✓ Loaded {count} contracts into database")

    # Show top salaries
    print("\nTop 10 salaries for 2026:")
    top_salaries = conn.execute("""
        SELECT player_name, team_code, salary_2026
        FROM raw_contracts
        WHERE salary_2026 IS NOT NULL
        ORDER BY salary_2026 DESC
        LIMIT 10
    """).fetchall()

    for player_name, team, salary in top_salaries:
        print(f"  {player_name:25} {team:4} ${salary:>12,.0f}")

    # Show Mariners contracts
    print("\nMariners contracts:")
    mariners = conn.execute("""
        SELECT player_name, salary_2026, contract_type, end_season
        FROM raw_contracts
        WHERE team_code = 'SEA'
        ORDER BY salary_2026 DESC
    """).fetchall()

    for player_name, salary, contract_type, end_season in mariners:
        salary_str = f"${salary:>10,.0f}" if salary else "TBD"
        print(f"  {player_name:25} {salary_str:15} {contract_type or 'N/A':15} (through {end_season or '?'})")

    conn.close()


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("Contract Data Loader")
    print("=" * 80)

    project_root = Path(__file__).parent.parent.parent
    db_path = project_root / 'baseball.db'
    contracts_file = project_root / 'data' / 'raw' / 'contracts' / 'contracts_2026.json'

    if not contracts_file.exists():
        print(f"Error: {contracts_file} not found")
        print("Run: uv run python scripts/fetch/fetch_contracts.py")
        return

    load_contracts(str(db_path), contracts_file)

    print("\n" + "=" * 80)
    print("Next: Run dbt to join with projections!")
    print("  uv run dbt run --project-dir ./baseball_dbt --profiles-dir .")
    print("=" * 80)


if __name__ == "__main__":
    main()
