"""
Load fielding data into SQLite database.
"""

import sqlite3
import pandas as pd
from pathlib import Path
from datetime import datetime


def load_fielding_data(db_path: str, fielding_file: Path, season: int):
    """Load fielding data into database."""

    conn = sqlite3.connect(db_path)

    # Create fielding table
    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_fielding_stats (
            player_id TEXT,
            mlbam_id INTEGER,
            player_name TEXT,
            team_code TEXT,
            season INTEGER,
            position TEXT,
            innings REAL,
            r_sz REAL,
            r_cera REAL,
            r_sb REAL,
            r_gdp REAL,
            r_arm REAL,
            r_gfp REAL,
            r_pm REAL,
            r_ts REAL,
            drs REAL,
            arm INTEGER,
            dpr REAL,
            rng_r REAL,
            err_r REAL,
            uzr REAL,
            uzr_150 REAL,
            frm REAL,
            oaa INTEGER,
            frv REAL,
            def REAL,
            created_at TEXT,
            PRIMARY KEY (player_id, season, position)
        )
    """)

    # Read CSV
    df = pd.read_csv(fielding_file)

    # Standardize column names
    df = df.rename(columns={
        'Name': 'player_name',
        'Team': 'team_code',
        'Pos': 'position',
        'Inn': 'innings',
        'rSZ': 'r_sz',
        'rCERA': 'r_cera',
        'rSB': 'r_sb',
        'rGDP': 'r_gdp',
        'rARM': 'r_arm',
        'rGFP': 'r_gfp',
        'rPM': 'r_pm',
        'rTS': 'r_ts',
        'DRS': 'drs',
        'ARM': 'arm',
        'DPR': 'dpr',
        'RngR': 'rng_r',
        'ErrR': 'err_r',
        'UZR': 'uzr',
        'UZR/150': 'uzr_150',
        'FRM': 'frm',
        'OAA': 'oaa',
        'FRV': 'frv',
        'Def': 'def',
        'PlayerId': 'player_id',
        'MLBAMID': 'mlbam_id'
    })

    # Add season and timestamp
    df['season'] = season
    df['created_at'] = datetime.now().isoformat()

    # Clean team codes (handle free agents and traded players)
    df['team_code'] = df['team_code'].replace({
        '- - -': 'FA',
        'SFG': 'SF',
        'KCR': 'KC',
        'SDP': 'SD',
        'TBR': 'TB',
        'WSN': 'WSH',
        'ATH': 'OAK'  # Athletics moved but still OAK for our purposes
    })

    # Select and order columns
    columns = [
        'player_id', 'mlbam_id', 'player_name', 'team_code', 'season', 'position',
        'innings', 'r_sz', 'r_cera', 'r_sb', 'r_gdp', 'r_arm', 'r_gfp', 'r_pm',
        'r_ts', 'drs', 'arm', 'dpr', 'rng_r', 'err_r', 'uzr', 'uzr_150', 'frm',
        'oaa', 'frv', 'def', 'created_at'
    ]

    df = df[columns]

    # Delete existing data for this season
    conn.execute("DELETE FROM raw_fielding_stats WHERE season = ?", (season,))

    # Insert data
    df.to_sql('raw_fielding_stats', conn, if_exists='append', index=False)

    conn.commit()

    # Show summary
    count = conn.execute(
        "SELECT COUNT(*) FROM raw_fielding_stats WHERE season = ?",
        (season,)
    ).fetchone()[0]

    print(f"\n✓ Loaded {count} fielding records for {season}")

    # Show position breakdown
    print(f"\nPosition breakdown:")
    pos_counts = conn.execute("""
        SELECT position, COUNT(*) as count
        FROM raw_fielding_stats
        WHERE season = ?
        GROUP BY position
        ORDER BY count DESC
    """, (season,)).fetchall()

    for pos, count in pos_counts:
        print(f"  {pos:3} {count:4} players")

    # Show multi-position players
    print(f"\nSample multi-position players (100+ innings at multiple positions):")
    multi_pos = conn.execute("""
        WITH player_positions AS (
            SELECT
                player_name,
                team_code,
                COUNT(DISTINCT position) as positions_played,
                GROUP_CONCAT(position || ':' || CAST(ROUND(innings) AS INTEGER), ', ') as position_detail
            FROM raw_fielding_stats
            WHERE season = ?
              AND innings >= 100
            GROUP BY player_id
            HAVING COUNT(DISTINCT position) >= 2
        )
        SELECT
            player_name,
            team_code,
            positions_played,
            position_detail
        FROM player_positions
        ORDER BY positions_played DESC, player_name
        LIMIT 10
    """, (season,)).fetchall()

    for name, team, count, detail in multi_pos:
        print(f"  {name:25} {team:4} {count} positions: {detail}")

    # Show Mariners fielders
    print(f"\nMariners fielding stats:")
    mariners = conn.execute("""
        SELECT
            player_name,
            position,
            ROUND(innings, 1) as innings,
            drs,
            ROUND(uzr, 1) as uzr,
            oaa
        FROM raw_fielding_stats
        WHERE team_code = 'SEA'
          AND season = ?
        ORDER BY innings DESC
    """, (season,)).fetchall()

    for name, pos, inn, drs, uzr, oaa in mariners[:15]:
        drs_str = f"{drs:+.0f}" if drs else "N/A"
        uzr_str = f"{uzr:+.1f}" if uzr else "N/A"
        oaa_str = f"{oaa:+d}" if oaa else "N/A"
        print(f"  {name:20} {pos:3} {inn:7.1f} inn  DRS: {drs_str:>4}  UZR: {uzr_str:>6}  OAA: {oaa_str:>4}")

    conn.close()


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("Fielding Data Loader")
    print("=" * 80)

    project_root = Path(__file__).parent.parent.parent
    db_path = project_root / 'baseball.db'
    fielding_dir = project_root / 'data' / 'raw' / 'fielding'

    # Load all available fielding files
    fielding_files = {
        2022: fielding_dir / 'fg fielding 2022 min 20 innings.csv',
        2023: fielding_dir / 'fg fielding 2023 min 20 innings.csv',
        2024: fielding_dir / 'fg fielding 2024 min 20 innings.csv',
        2025: fielding_dir / 'fg fielding 2025 min 20 innings.csv',
    }

    loaded_count = 0
    for season, file_path in sorted(fielding_files.items()):
        if file_path.exists():
            load_fielding_data(str(db_path), file_path, season=season)
            loaded_count += 1
        else:
            print(f"  ⚠ {season}: File not found - {file_path}")

    print("\n" + "=" * 80)
    print(f"✓ Loaded fielding data for {loaded_count} seasons")
    print("Next: Build dbt models for position flexibility")
    print("=" * 80)


if __name__ == "__main__":
    main()
