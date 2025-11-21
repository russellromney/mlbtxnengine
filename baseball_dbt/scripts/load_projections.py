"""
Load Steamer projection data into raw_batting_projections and raw_pitching_projections tables
"""
import sqlite3
import pandas as pd
from pathlib import Path
from datetime import datetime

DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"
DATA_DIR = Path(__file__).parent.parent.parent / "data" / "raw" / "projections"

def load_projections():
    """Load all Steamer projection CSVs"""

    conn = sqlite3.connect(DB_PATH)
    created_at = datetime.now().isoformat()

    # Drop and recreate batting projections table
    print("Dropping existing raw_batting_projections table...")
    conn.execute("DROP TABLE IF EXISTS raw_batting_projections")

    create_batting_sql = """
    CREATE TABLE raw_batting_projections (
        system_id TEXT,
        player_name TEXT,
        team TEXT,
        projection_season INTEGER,
        -- Core stats
        g INTEGER,
        pa INTEGER,
        ab INTEGER,
        h INTEGER,
        hr INTEGER,
        r INTEGER,
        rbi INTEGER,
        sb INTEGER,
        bb_pct REAL,
        k_pct REAL,
        avg REAL,
        obp REAL,
        slg REAL,
        woba REAL,
        wrc_plus INTEGER,
        bsr REAL,
        off REAL,
        def REAL,
        war REAL,
        -- Identifiers
        player_id TEXT,
        mlbam_id TEXT,
        -- Metadata
        created_at TEXT,
        PRIMARY KEY (player_id, projection_season, system_id)
    )
    """
    conn.execute(create_batting_sql)
    print("Created raw_batting_projections table")

    # Drop and recreate pitching projections table
    print("Dropping existing raw_pitching_projections table...")
    conn.execute("DROP TABLE IF EXISTS raw_pitching_projections")

    create_pitching_sql = """
    CREATE TABLE raw_pitching_projections (
        system_id TEXT,
        player_name TEXT,
        team TEXT,
        projection_season INTEGER,
        -- Core stats
        w INTEGER,
        l INTEGER,
        sv INTEGER,
        g INTEGER,
        gs INTEGER,
        ip REAL,
        k_per_9 REAL,
        bb_per_9 REAL,
        hr_per_9 REAL,
        babip REAL,
        era REAL,
        fip REAL,
        xfip REAL,
        war REAL,
        -- Identifiers
        player_id TEXT,
        mlbam_id TEXT,
        -- Metadata
        created_at TEXT,
        PRIMARY KEY (player_id, projection_season, system_id)
    )
    """
    conn.execute(create_pitching_sql)
    print("Created raw_pitching_projections table")

    # Find all projection CSVs
    csv_files = sorted(DATA_DIR.glob("steamer_*.csv"))
    print(f"Found {len(csv_files)} CSV files")

    total_bat_rows = 0
    total_pit_rows = 0

    for csv_file in csv_files:
        # Parse filename: steamer_2026_bat.csv
        parts = csv_file.stem.split('_')
        if len(parts) != 3:
            print(f"Skipping {csv_file.name} - unexpected format")
            continue

        system = parts[0]  # 'steamer'
        season = int(parts[1])  # 2026
        player_type = parts[2]  # 'bat' or 'pit'

        print(f"Loading {csv_file.name} (system={system}, season={season}, type={player_type})...")

        df = pd.read_csv(csv_file)
        df['created_at'] = created_at

        if player_type == 'bat':
            # Map to batting table schema
            df_mapped = pd.DataFrame({
                'system_id': system,
                'player_name': df['Name'],
                'team': df['Team'],
                'projection_season': season,
                'g': df.get('G'),
                'pa': df.get('PA'),
                'ab': df.get('AB'),
                'h': df.get('H'),
                'hr': df.get('HR'),
                'r': df.get('R'),
                'rbi': df.get('RBI'),
                'sb': df.get('SB'),
                'bb_pct': df.get('BB%'),
                'k_pct': df.get('K%'),
                'avg': df.get('AVG'),
                'obp': df.get('OBP'),
                'slg': df.get('SLG'),
                'woba': df.get('wOBA'),
                'wrc_plus': df.get('wRC+'),
                'bsr': df.get('BsR'),
                'off': df.get('Off'),
                'def': df.get('Def'),
                'war': df.get('WAR'),
                'player_id': df.get('PlayerId'),
                'mlbam_id': df.get('MLBAMID'),
                'created_at': created_at
            })

            # Drop duplicates based on primary key
            df_mapped = df_mapped.drop_duplicates(subset=['player_id', 'projection_season', 'system_id'], keep='first')

            df_mapped.to_sql('raw_batting_projections', conn, if_exists='append', index=False)
            total_bat_rows += len(df_mapped)
            print(f"  Added {len(df_mapped)} batting rows")

        elif player_type == 'pit':
            # Map to pitching table schema
            df_mapped = pd.DataFrame({
                'system_id': system,
                'player_name': df['Name'],
                'team': df['Team'],
                'projection_season': season,
                'w': df.get('W'),
                'l': df.get('L'),
                'sv': df.get('SV'),
                'g': df.get('G'),
                'gs': df.get('GS'),
                'ip': df.get('IP'),
                'k_per_9': df.get('K/9'),
                'bb_per_9': df.get('BB/9'),
                'hr_per_9': df.get('HR/9'),
                'babip': df.get('BABIP'),
                'era': df.get('ERA'),
                'fip': df.get('FIP'),
                'xfip': df.get('xFIP'),
                'war': df.get('WAR'),
                'player_id': df.get('PlayerId'),
                'mlbam_id': df.get('MLBAMID'),
                'created_at': created_at
            })

            # Drop duplicates based on primary key
            df_mapped = df_mapped.drop_duplicates(subset=['player_id', 'projection_season', 'system_id'], keep='first')

            df_mapped.to_sql('raw_pitching_projections', conn, if_exists='append', index=False)
            total_pit_rows += len(df_mapped)
            print(f"  Added {len(df_mapped)} pitching rows")

    conn.commit()
    conn.close()

    print(f"\nTotal batting rows loaded: {total_bat_rows}")
    print(f"Total pitching rows loaded: {total_pit_rows}")
    print("Done!")

if __name__ == "__main__":
    load_projections()
