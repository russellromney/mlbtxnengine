"""
Load historical batting and pitching stats into raw_historical_batting and raw_historical_pitching tables
"""
import sqlite3
import pandas as pd
from pathlib import Path
from datetime import datetime

DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"
DATA_DIR = Path(__file__).parent.parent.parent / "data" / "raw" / "historical_stats"

def load_historical_stats():
    """Load historical stats CSVs"""

    conn = sqlite3.connect(DB_PATH)
    created_at = datetime.now().isoformat()

    # Drop and recreate batting table
    print("Dropping existing raw_historical_batting table...")
    conn.execute("DROP TABLE IF EXISTS raw_historical_batting")

    create_batting_sql = """
    CREATE TABLE raw_historical_batting (
        player_id TEXT,
        season INTEGER,
        player_name TEXT,
        team TEXT,
        age INTEGER,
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
        ops REAL,
        woba REAL,
        wrc_plus INTEGER,
        bsr REAL,
        off REAL,
        def REAL,
        war REAL,
        created_at TEXT,
        PRIMARY KEY (player_id, season)
    )
    """
    conn.execute(create_batting_sql)
    print("Created raw_historical_batting table")

    # Drop and recreate pitching table
    print("Dropping existing raw_historical_pitching table...")
    conn.execute("DROP TABLE IF EXISTS raw_historical_pitching")

    create_pitching_sql = """
    CREATE TABLE raw_historical_pitching (
        player_id TEXT,
        season INTEGER,
        player_name TEXT,
        team TEXT,
        age INTEGER,
        w INTEGER,
        l INTEGER,
        sv INTEGER,
        g INTEGER,
        gs INTEGER,
        ip REAL,
        era REAL,
        fip REAL,
        xfip REAL,
        k_per_9 REAL,
        bb_per_9 REAL,
        hr_per_9 REAL,
        babip REAL,
        war REAL,
        created_at TEXT,
        PRIMARY KEY (player_id, season)
    )
    """
    conn.execute(create_pitching_sql)
    print("Created raw_historical_pitching table")

    # Load batting stats
    batting_file = DATA_DIR / "batting_stats_2017_2025.csv"
    if batting_file.exists():
        print(f"Loading {batting_file.name}...")
        df = pd.read_csv(batting_file)

        # Map to batting table schema (FanGraphs comprehensive export)
        df_mapped = pd.DataFrame({
            'player_id': df['IDfg'],
            'season': df['Season'],
            'player_name': df['Name'],
            'team': df['Team'],
            'age': df['Age'],
            'g': df['G'],
            'pa': df['PA'],
            'ab': df['AB'],
            'h': df['H'],
            'hr': df['HR'],
            'r': df['R'],
            'rbi': df['RBI'],
            'sb': df['SB'],
            'bb_pct': df['BB%'],
            'k_pct': df['K%'],
            'avg': df['AVG'],
            'obp': df['OBP'],
            'slg': df['SLG'],
            'ops': df['OPS'],
            'woba': df['wOBA'],
            'wrc_plus': df['wRC+'],
            'bsr': df.get('BsR'),
            'off': df.get('Off'),
            'def': df.get('Def'),
            'war': df['WAR'],
            'created_at': created_at
        })

        df_mapped.to_sql('raw_historical_batting', conn, if_exists='append', index=False)
        print(f"  Added {len(df_mapped)} batting rows")

    # Load pitching stats
    pitching_file = DATA_DIR / "pitching_stats_2017_2025.csv"
    if pitching_file.exists():
        print(f"Loading {pitching_file.name}...")
        df = pd.read_csv(pitching_file)

        # Map to pitching table schema
        df_mapped = pd.DataFrame({
            'player_id': df['IDfg'],
            'season': df['Season'],
            'player_name': df['Name'],
            'team': df['Team'],
            'age': df['Age'],
            'w': df['W'],
            'l': df['L'],
            'sv': df['SV'],
            'g': df['G'],
            'gs': df['GS'],
            'ip': df['IP'],
            'era': df['ERA'],
            'fip': df['FIP'],
            'xfip': df['xFIP'],
            'k_per_9': df['K/9'],
            'bb_per_9': df['BB/9'],
            'hr_per_9': df['HR/9'],
            'babip': df['BABIP'],
            'war': df['WAR'],
            'created_at': created_at
        })

        df_mapped.to_sql('raw_historical_pitching', conn, if_exists='append', index=False)
        print(f"  Added {len(df_mapped)} pitching rows")

    conn.commit()
    conn.close()
    print("Done!")

if __name__ == "__main__":
    load_historical_stats()
