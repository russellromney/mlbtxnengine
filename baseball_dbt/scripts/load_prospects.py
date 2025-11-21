"""
Load FanGraphs prospect board data into raw_fg_prospect_rankings table
"""
import sqlite3
import pandas as pd
from pathlib import Path
from datetime import datetime
import re

DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"
DATA_DIR = Path(__file__).parent.parent.parent / "data" / "raw" / "prospects"

def load_prospects():
    """Load all FanGraphs prospect board CSVs"""

    conn = sqlite3.connect(DB_PATH)
    created_at = datetime.now().isoformat()

    # Drop and recreate table
    print("Dropping existing raw_fg_prospect_rankings table...")
    conn.execute("DROP TABLE IF EXISTS raw_fg_prospect_rankings")

    create_sql = """
    CREATE TABLE raw_fg_prospect_rankings (
        player_id TEXT,
        player_name TEXT,
        rank INTEGER,
        org_rank INTEGER,
        team_code TEXT,
        position TEXT,
        fv REAL,
        eta INTEGER,
        risk TEXT,
        hit_present REAL,
        game_present REAL,
        raw_present REAL,
        spd_present REAL,
        age REAL,
        height TEXT,
        weight INTEGER,
        bats TEXT,
        throws TEXT,
        year INTEGER,
        season TEXT,
        source TEXT,
        created_at TEXT,
        PRIMARY KEY (player_id, year, season)
    )
    """
    conn.execute(create_sql)
    print("Created raw_fg_prospect_rankings table")

    # Find all prospect board CSVs
    csv_files = sorted(DATA_DIR.glob("fg board *.csv"))
    print(f"Found {len(csv_files)} CSV files")

    total_rows = 0

    for csv_file in csv_files:
        # Parse filename: "fg board 2025.csv" or "fg board 2024 updated.csv"
        filename = csv_file.stem

        # Extract year
        year_match = re.search(r'(\d{4})', filename)
        if not year_match:
            print(f"Skipping {csv_file.name} - couldn't parse year")
            continue

        year = int(year_match.group(1))

        # Determine season (preseason vs midseason)
        if 'updated' in filename.lower():
            season = 'midseason'
        else:
            season = 'preseason'

        print(f"Loading {csv_file.name} (year={year}, season={season})...")

        df = pd.read_csv(csv_file)

        # Map to table schema
        df_mapped = pd.DataFrame({
            'player_id': df.get('PlayerId'),
            'player_name': df.get('Name'),
            'rank': df.get('Top 100'),  # Overall rank
            'org_rank': df.get('Org Rk'),  # Organizational rank
            'team_code': df.get('Org'),
            'position': df.get('Pos'),
            'fv': df.get('FV'),  # Future Value grade
            'eta': df.get('ETA'),
            'risk': df.get('Risk'),
            'hit_present': None,  # Not in this format
            'game_present': None,
            'raw_present': None,
            'spd_present': None,
            'age': df.get('Age'),
            'height': df.get('Ht'),
            'weight': df.get('Wt'),
            'bats': df.get('B'),
            'throws': df.get('T'),
            'year': year,
            'season': season,
            'source': 'FanGraphs',
            'created_at': created_at
        })

        # Drop duplicates based on primary key
        df_mapped = df_mapped.drop_duplicates(subset=['player_id', 'year', 'season'], keep='first')

        df_mapped.to_sql('raw_fg_prospect_rankings', conn, if_exists='append', index=False)
        rows_added = len(df_mapped)
        total_rows += rows_added
        print(f"  Added {rows_added} rows")

    conn.commit()
    conn.close()

    print(f"\nTotal rows loaded: {total_rows}")
    print("Done!")

if __name__ == "__main__":
    load_prospects()
