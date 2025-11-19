"""
Load historical MLB stats into SQLite database.
"""

import sqlite3
import pandas as pd
from pathlib import Path
from datetime import datetime


def load_historical_batting(db_path: str, batting_file: Path):
    """Load historical batting stats."""

    conn = sqlite3.connect(db_path)

    # Create table
    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_historical_batting (
            player_id TEXT,
            season INTEGER,
            player_name TEXT,
            team TEXT,
            age REAL,
            g INTEGER,
            ab INTEGER,
            pa INTEGER,
            h INTEGER,
            singles INTEGER,
            doubles INTEGER,
            triples INTEGER,
            hr INTEGER,
            r INTEGER,
            rbi INTEGER,
            bb INTEGER,
            so INTEGER,
            hbp INTEGER,
            sf INTEGER,
            sh INTEGER,
            gdp INTEGER,
            sb INTEGER,
            cs INTEGER,
            avg REAL,
            gb_fb REAL,
            ld_pct REAL,
            gb_pct REAL,
            fb_pct REAL,
            iffb_pct REAL,
            hr_fb REAL,
            iso REAL,
            babip REAL,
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
    """)

    # Clear existing
    conn.execute("DELETE FROM raw_historical_batting")

    # Load CSV
    df = pd.read_csv(batting_file)

    # Standardize columns
    df = df.rename(columns={
        'IDfg': 'player_id',
        'Season': 'season',
        'Name': 'player_name',
        'Team': 'team',
        'Age': 'age',
        'G': 'g',
        'AB': 'ab',
        'PA': 'pa',
        'H': 'h',
        '1B': 'singles',
        '2B': 'doubles',
        '3B': 'triples',
        'HR': 'hr',
        'R': 'r',
        'RBI': 'rbi',
        'BB': 'bb',
        'SO': 'so',
        'HBP': 'hbp',
        'SF': 'sf',
        'SH': 'sh',
        'GDP': 'gdp',
        'SB': 'sb',
        'CS': 'cs',
        'AVG': 'avg',
        'GB/FB': 'gb_fb',
        'LD%': 'ld_pct',
        'GB%': 'gb_pct',
        'FB%': 'fb_pct',
        'IFFB%': 'iffb_pct',
        'HR/FB': 'hr_fb',
        'ISO': 'iso',
        'BABIP': 'babip',
        'OBP': 'obp',
        'SLG': 'slg',
        'OPS': 'ops',
        'wOBA': 'woba',
        'wRC+': 'wrc_plus',
        'BsR': 'bsr',
        'Off': 'off',
        'Def': 'def',
        'WAR': 'war'
    })

    df['created_at'] = datetime.now().isoformat()

    # Select columns that exist
    columns = [
        'player_id', 'season', 'player_name', 'team', 'age', 'g', 'ab', 'pa',
        'h', 'singles', 'doubles', 'triples', 'hr', 'r', 'rbi', 'bb', 'so',
        'hbp', 'sf', 'sh', 'gdp', 'sb', 'cs', 'avg', 'gb_fb', 'ld_pct',
        'gb_pct', 'fb_pct', 'iffb_pct', 'hr_fb', 'iso', 'babip', 'obp',
        'slg', 'ops', 'woba', 'wrc_plus', 'bsr', 'off', 'def', 'war',
        'created_at'
    ]

    # Ensure columns exist
    for col in columns:
        if col not in df.columns:
            df[col] = None

    df = df[columns]

    # Load to database
    df.to_sql('raw_historical_batting', conn, if_exists='append', index=False)

    conn.commit()

    # Summary
    count = conn.execute("SELECT COUNT(*) FROM raw_historical_batting").fetchone()[0]
    print(f"\n✓ Loaded {count} batting records")

    # Top WARs by season
    print("\nTop 5 hitters by WAR (each season):")
    top_wars = conn.execute("""
        SELECT season, player_name, team, ROUND(war, 1) as war
        FROM raw_historical_batting
        WHERE war IS NOT NULL
        ORDER BY season DESC, war DESC
        LIMIT 15
    """).fetchall()

    current_season = None
    count = 0
    for season, name, team, war in top_wars:
        if season != current_season:
            if count >= 5:
                break
            current_season = season
            print(f"\n  {season}:")
            count += 1
        if count <= 5:
            print(f"    {name:25} {team:4} {war:4.1f} WAR")

    conn.close()


def load_historical_pitching(db_path: str, pitching_file: Path):
    """Load historical pitching stats."""

    conn = sqlite3.connect(db_path)

    # Create table
    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_historical_pitching (
            player_id TEXT,
            season INTEGER,
            player_name TEXT,
            team TEXT,
            age REAL,
            w INTEGER,
            l INTEGER,
            era REAL,
            g INTEGER,
            gs INTEGER,
            cg INTEGER,
            sho INTEGER,
            sv INTEGER,
            bs INTEGER,
            ip REAL,
            tbf INTEGER,
            h INTEGER,
            r INTEGER,
            er INTEGER,
            hr INTEGER,
            bb INTEGER,
            ibb INTEGER,
            hbp INTEGER,
            wp INTEGER,
            bk INTEGER,
            so INTEGER,
            gb_pct REAL,
            fb_pct REAL,
            ld_pct REAL,
            iffb_pct REAL,
            hr_fb REAL,
            avg REAL,
            whip REAL,
            babip REAL,
            lob_pct REAL,
            fip REAL,
            xfip REAL,
            k_9 REAL,
            bb_9 REAL,
            k_bb REAL,
            war REAL,
            created_at TEXT,
            PRIMARY KEY (player_id, season)
        )
    """)

    # Clear existing
    conn.execute("DELETE FROM raw_historical_pitching")

    # Load CSV
    df = pd.read_csv(pitching_file)

    # Standardize columns
    df = df.rename(columns={
        'IDfg': 'player_id',
        'Season': 'season',
        'Name': 'player_name',
        'Team': 'team',
        'Age': 'age',
        'W': 'w',
        'L': 'l',
        'ERA': 'era',
        'G': 'g',
        'GS': 'gs',
        'CG': 'cg',
        'ShO': 'sho',
        'SV': 'sv',
        'BS': 'bs',
        'IP': 'ip',
        'TBF': 'tbf',
        'H': 'h',
        'R': 'r',
        'ER': 'er',
        'HR': 'hr',
        'BB': 'bb',
        'IBB': 'ibb',
        'HBP': 'hbp',
        'WP': 'wp',
        'BK': 'bk',
        'SO': 'so',
        'GB%': 'gb_pct',
        'FB%': 'fb_pct',
        'LD%': 'ld_pct',
        'IFFB%': 'iffb_pct',
        'HR/FB': 'hr_fb',
        'AVG': 'avg',
        'WHIP': 'whip',
        'BABIP': 'babip',
        'LOB%': 'lob_pct',
        'FIP': 'fip',
        'xFIP': 'xfip',
        'K/9': 'k_9',
        'BB/9': 'bb_9',
        'K/BB': 'k_bb',
        'WAR': 'war'
    })

    df['created_at'] = datetime.now().isoformat()

    # Select columns
    columns = [
        'player_id', 'season', 'player_name', 'team', 'age', 'w', 'l', 'era',
        'g', 'gs', 'cg', 'sho', 'sv', 'bs', 'ip', 'tbf', 'h', 'r', 'er', 'hr',
        'bb', 'ibb', 'hbp', 'wp', 'bk', 'so', 'gb_pct', 'fb_pct', 'ld_pct',
        'iffb_pct', 'hr_fb', 'avg', 'whip', 'babip', 'lob_pct', 'fip', 'xfip',
        'k_9', 'bb_9', 'k_bb', 'war', 'created_at'
    ]

    for col in columns:
        if col not in df.columns:
            df[col] = None

    df = df[columns]

    # Load to database
    df.to_sql('raw_historical_pitching', conn, if_exists='append', index=False)

    conn.commit()

    # Summary
    count = conn.execute("SELECT COUNT(*) FROM raw_historical_pitching").fetchone()[0]
    print(f"\n✓ Loaded {count} pitching records")

    # Top WARs
    print("\nTop 5 pitchers by WAR (each season):")
    top_wars = conn.execute("""
        SELECT season, player_name, team, ROUND(war, 1) as war
        FROM raw_historical_pitching
        WHERE war IS NOT NULL
        ORDER BY season DESC, war DESC
        LIMIT 15
    """).fetchall()

    current_season = None
    count = 0
    for season, name, team, war in top_wars:
        if season != current_season:
            if count >= 5:
                break
            current_season = season
            print(f"\n  {season}:")
            count += 1
        if count <= 5:
            print(f"    {name:25} {team:4} {war:4.1f} WAR")

    conn.close()


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("Historical Stats Loader")
    print("=" * 80)

    project_root = Path(__file__).parent.parent.parent
    db_path = project_root / 'baseball.db'
    stats_dir = project_root / 'data' / 'raw' / 'historical_stats'

    batting_file = stats_dir / 'batting_stats_2017_2025.csv'
    pitching_file = stats_dir / 'pitching_stats_2017_2025.csv'

    if batting_file.exists():
        load_historical_batting(str(db_path), batting_file)
    else:
        print(f"Error: {batting_file} not found")

    if pitching_file.exists():
        load_historical_pitching(str(db_path), pitching_file)
    else:
        print(f"Error: {pitching_file} not found")

    print("\n" + "=" * 80)
    print("Next: Analyze prospect outcomes!")
    print("=" * 80)


if __name__ == "__main__":
    main()
