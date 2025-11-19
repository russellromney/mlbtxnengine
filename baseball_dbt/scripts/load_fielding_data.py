"""
Load FanGraphs Advanced fielding data into raw_fielding_stats table
"""
import sqlite3
import pandas as pd
from pathlib import Path
from datetime import datetime

# Database path
DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"
DATA_DIR = Path(__file__).parent.parent.parent / "data" / "raw" / "fielding" / "advanced"

def load_fielding_data():
    """Load all fielding CSVs into raw_fielding_stats table"""

    conn = sqlite3.connect(DB_PATH)

    # Drop and recreate table
    print("Dropping existing raw_fielding_stats table...")
    conn.execute("DROP TABLE IF EXISTS raw_fielding_stats")

    # Create table schema
    create_table_sql = """
    CREATE TABLE raw_fielding_stats (
        player_id TEXT,
        mlbam_id INTEGER,
        player_name TEXT,
        team_code TEXT,
        season INTEGER,
        position TEXT,
        innings REAL,
        games REAL,
        drs REAL,
        uzr REAL,
        oaa REAL,
        uzr_150 REAL,
        def REAL,
        arm REAL,
        rng_r REAL,
        err_r REAL,
        frm REAL,
        r_sz REAL,
        r_cera REAL,
        r_sb REAL,
        r_gdp REAL,
        r_arm REAL,
        r_gfp REAL,
        r_pm REAL,
        r_ts REAL,
        created_at TEXT,
        PRIMARY KEY (player_id, season, position)
    )
    """
    conn.execute(create_table_sql)
    print("Created raw_fielding_stats table")

    # Find all CSV files
    csv_files = sorted(DATA_DIR.glob("*.csv"))
    print(f"Found {len(csv_files)} CSV files")

    total_rows = 0
    created_at = datetime.now().isoformat()

    for csv_file in csv_files:
        # Extract year from filename: "fg fielding 2024 min 20 innings.csv"
        year_str = csv_file.stem.split()[2]
        try:
            season = int(year_str)
        except ValueError:
            print(f"Skipping {csv_file.name} - couldn't parse year")
            continue

        print(f"Loading {csv_file.name} (season {season})...")

        # Read CSV
        df = pd.read_csv(csv_file)

        # Filter out pitchers
        df = df[df['Pos'] != 'P'].copy()

        # Standardize column names
        df['season'] = season
        df['games'] = (df['Inn'] / 9.0).round(0)
        df['created_at'] = created_at

        # Rename to match table schema
        column_mapping = {
            'PlayerId': 'player_id',
            'MLBAMID': 'mlbam_id',
            'Name': 'player_name',
            'Team': 'team_code',
            'Pos': 'position',
            'Inn': 'innings',
            'DRS': 'drs',
            'UZR': 'uzr',
            'OAA': 'oaa',
            'UZR/150': 'uzr_150',
            'Def': 'def',
            'ARM': 'arm',
            'RngR': 'rng_r',
            'ErrR': 'err_r',
            'FRM': 'frm',
            'rSZ': 'r_sz',
            'rCERA': 'r_cera',
            'rSB': 'r_sb',
            'rGDP': 'r_gdp',
            'rARM': 'r_arm',
            'rGFP': 'r_gfp',
            'rPM': 'r_pm',
            'rTS': 'r_ts'
        }

        df = df.rename(columns=column_mapping)

        # Select only columns we need
        columns_to_keep = [
            'player_id', 'mlbam_id', 'player_name', 'team_code', 'season',
            'position', 'innings', 'games', 'drs', 'uzr', 'oaa', 'uzr_150',
            'def', 'arm', 'rng_r', 'err_r', 'frm', 'r_sz', 'r_cera', 'r_sb',
            'r_gdp', 'r_arm', 'r_gfp', 'r_pm', 'r_ts', 'created_at'
        ]

        df = df[columns_to_keep]

        # Insert into database
        df.to_sql('raw_fielding_stats', conn, if_exists='append', index=False)

        rows_added = len(df)
        total_rows += rows_added
        print(f"  Added {rows_added} rows")

    conn.commit()
    conn.close()

    print(f"\nTotal rows loaded: {total_rows}")
    print("Done!")

if __name__ == "__main__":
    load_fielding_data()
