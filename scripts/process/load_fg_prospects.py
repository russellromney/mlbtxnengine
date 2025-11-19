"""
Load FanGraphs prospect rankings into SQLite database.
"""

import sqlite3
import pandas as pd
from pathlib import Path
from datetime import datetime
import re


def parse_year_from_filename(filename: str) -> tuple[int, str]:
    """
    Extract year and season from filename.

    Returns:
        (year, season) where season is 'preseason' or 'midseason'
    """
    # Extract year
    year_match = re.search(r'(\d{4})', filename)
    year = int(year_match.group(1)) if year_match else None

    # Check if midseason (either "midseason" or "updated")
    season = 'midseason' if ('midseason' in filename.lower() or 'updated' in filename.lower()) else 'preseason'

    return year, season


def parse_grade(grade_str):
    """
    Parse FanGraphs grade format like "50 / 50" or "60 / 55".

    Returns the present grade (first number).
    """
    if pd.isna(grade_str) or grade_str == '':
        return None

    try:
        # Format is "present / future"
        parts = str(grade_str).split('/')
        if len(parts) >= 1:
            return float(parts[0].strip())
    except:
        return None

    return None


def load_fg_prospects_file(db_path: str, prospects_file: Path):
    """Load a single FanGraphs prospects file."""

    year, season = parse_year_from_filename(prospects_file.name)

    if not year:
        print(f"  ⚠ Could not parse year from {prospects_file.name}")
        return 0

    conn = sqlite3.connect(db_path)

    # Read CSV
    df = pd.read_csv(prospects_file)

    # Parse tool grades (present / future format)
    df['hit_present'] = df['Hit'].apply(parse_grade) if 'Hit' in df.columns else None
    df['game_present'] = df['Game'].apply(parse_grade) if 'Game' in df.columns else None
    df['raw_present'] = df['Raw'].apply(parse_grade) if 'Raw' in df.columns else None
    df['spd_present'] = df['Spd'].apply(parse_grade) if 'Spd' in df.columns else None

    # Standardize columns
    df = df.rename(columns={
        'Name': 'player_name',
        'Org': 'team_code',
        'Pos': 'position',
        'FV': 'fv',  # Future Value (overall grade)
        'Top 100': 'rank',  # Top 100 rank (if applicable)
        'Org Rk': 'org_rank',  # Rank within organization
        'ETA': 'eta',
        'Risk': 'risk',
        'Age': 'age',
        'Ht': 'height',
        'Wt': 'weight',
        'B': 'bats',
        'T': 'throws',
        'playerId': 'player_id'
    })

    # Add metadata
    df['year'] = year
    df['season'] = season
    df['source'] = 'fangraphs'
    df['created_at'] = datetime.now().isoformat()

    # Handle team codes
    df['team_code'] = df['team_code'].replace({
        'KCR': 'KC',
        'SDP': 'SD',
        'SFG': 'SF',
        'TBR': 'TB',
        'WSN': 'WSH'
    })

    # Select columns for database
    columns = [
        'player_id', 'player_name', 'rank', 'org_rank', 'team_code', 'position',
        'fv', 'eta', 'risk', 'hit_present', 'game_present', 'raw_present',
        'spd_present', 'age', 'height', 'weight', 'bats', 'throws',
        'year', 'season', 'source', 'created_at'
    ]

    # Ensure all columns exist
    for col in columns:
        if col not in df.columns:
            df[col] = None

    df = df[columns]

    # Insert into database
    # Use INSERT OR REPLACE to handle duplicates
    df.to_sql('raw_fg_prospect_rankings', conn, if_exists='append', index=False)

    conn.commit()
    conn.close()

    return len(df)


def load_all_fg_prospects(db_path: str, prospects_dir: Path):
    """Load all FanGraphs prospect files."""

    conn = sqlite3.connect(db_path)

    # Create table
    conn.execute("""
        CREATE TABLE IF NOT EXISTS raw_fg_prospect_rankings (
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
    """)

    # Clear existing data
    conn.execute("DELETE FROM raw_fg_prospect_rankings")
    conn.commit()
    conn.close()

    print("\nLoading FanGraphs prospect rankings...")
    print("=" * 80)

    total_loaded = 0
    # Load both "fg board custom" and "fg board" files
    custom_files = list(prospects_dir.glob("fg board custom*.csv"))
    board_files = list(prospects_dir.glob("fg board 2*.csv"))  # Matches fg board 2017.csv, etc.
    files = sorted(custom_files + board_files)

    for file_path in files:
        count = load_fg_prospects_file(db_path, file_path)
        if count > 0:
            year, season = parse_year_from_filename(file_path.name)
            print(f"  ✓ {year} {season:10}: {count:4} prospects")
            total_loaded += count

    print("=" * 80)
    print(f"Total loaded: {total_loaded} prospect records")

    # Summary statistics
    conn = sqlite3.connect(db_path)

    # Year breakdown
    print("\nYear breakdown:")
    year_counts = conn.execute("""
        SELECT year, season, COUNT(*) as count
        FROM raw_fg_prospect_rankings
        GROUP BY year, season
        ORDER BY year DESC, season
    """).fetchall()

    for year, season, count in year_counts:
        print(f"  {year} {season:10}: {count:4} prospects")

    # Top prospects by FV (Future Value)
    print("\nTop 20 prospects by FV (all years):")
    top_fv = conn.execute("""
        SELECT DISTINCT
            player_name,
            team_code,
            position,
            fv,
            year,
            season
        FROM raw_fg_prospect_rankings
        WHERE fv IS NOT NULL
        ORDER BY fv DESC, year DESC
        LIMIT 20
    """).fetchall()

    for name, team, pos, fv, year, season in top_fv:
        try:
            fv_str = f"{float(str(fv).replace('+', '')):.0f}" if fv else "N/A"
        except:
            fv_str = str(fv) if fv else "N/A"
        print(f"  {year} {season:10} {name:25} {team or 'FA':4} {pos or 'N/A':3} FV: {fv_str}")

    # Mariners prospects
    print("\nMariners top prospects (FV >= 50):")
    mariners = conn.execute("""
        SELECT
            player_name,
            position,
            fv,
            rank,
            year,
            season
        FROM raw_fg_prospect_rankings
        WHERE team_code = 'SEA'
          AND fv >= 50
        ORDER BY year DESC, fv DESC
        LIMIT 20
    """).fetchall()

    for name, pos, fv, rank, year, season in mariners:
        rank_str = f"#{int(rank):3}" if rank else "   "
        try:
            fv_str = f"{float(str(fv).replace('+', '')):.0f}" if fv else "N/A"
        except:
            fv_str = str(fv) if fv else "N/A"
        print(f"  {year} {season:10} {rank_str} {name:25} {pos or 'N/A':3} FV: {fv_str}")

    conn.close()


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("FanGraphs Prospect Data Loader")
    print("=" * 80)

    project_root = Path(__file__).parent.parent.parent
    db_path = project_root / 'baseball.db'
    prospects_dir = project_root / 'data' / 'raw' / 'prospects'

    load_all_fg_prospects(str(db_path), prospects_dir)

    print("\n" + "=" * 80)
    print("Next: Build dbt staging models to merge FanGraphs + MLB Pipeline data")
    print("=" * 80)


if __name__ == "__main__":
    main()
