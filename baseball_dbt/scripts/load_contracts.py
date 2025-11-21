"""
Load contract data from JSON into SQLite
Source: data/raw/contracts/contracts_2026.json
"""
import sqlite3
import json
from pathlib import Path
from datetime import datetime

DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"
CONTRACTS_PATH = Path(__file__).parent.parent.parent / "data/raw/contracts/contracts_2026.json"

def load_contracts():
    """Load contract data from JSON file"""

    # Load JSON data
    print(f"Loading contracts from {CONTRACTS_PATH}...")
    with open(CONTRACTS_PATH, 'r') as f:
        contracts = json.load(f)

    print(f"Found {len(contracts)} contracts")

    conn = sqlite3.connect(DB_PATH)

    # Drop and recreate table
    print("Dropping existing raw_contracts table...")
    conn.execute("DROP TABLE IF EXISTS raw_contracts")

    create_sql = """
    CREATE TABLE raw_contracts (
        playerid INTEGER,
        mlbamid INTEGER,
        player_name TEXT,
        team_code TEXT,
        season INTEGER,
        contract_type TEXT,
        years_total REAL,
        contract_total REAL,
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
        service_time REAL,
        created_at TEXT
    )
    """
    conn.execute(create_sql)
    print("Created raw_contracts table")

    # Insert data
    created_at = datetime.now().isoformat()
    rows_inserted = 0

    for contract in contracts:
        conn.execute("""
            INSERT INTO raw_contracts VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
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
            created_at
        ))
        rows_inserted += 1

    conn.commit()
    print(f"Inserted {rows_inserted} contract records")

    conn.close()
    print("Done!")

if __name__ == "__main__":
    load_contracts()
