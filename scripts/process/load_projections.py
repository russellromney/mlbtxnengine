"""
Load projection data into SQLite with system tracking.

This script:
1. Reads metadata.json to understand projection systems
2. Loads each CSV file into SQLite
3. Tracks which projection system each row belongs to
4. Standardizes column names
"""

import sqlite3
import pandas as pd
import json
from pathlib import Path
from datetime import datetime


class ProjectionLoader:
    """Load projection data with system tracking."""

    def __init__(self, db_path: str):
        self.db_path = db_path
        self.conn = sqlite3.connect(db_path)
        print(f"Connected to database: {db_path}")

    def create_tables(self, recreate=False):
        """Create database tables if they don't exist."""

        if recreate:
            print("Dropping existing tables...")
            self.conn.execute("DROP TABLE IF EXISTS raw_batting_projections")
            self.conn.execute("DROP TABLE IF EXISTS raw_pitching_projections")
            self.conn.execute("DROP TABLE IF EXISTS projection_systems")
            self.conn.commit()

        # Projection systems metadata table
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS projection_systems (
                system_id TEXT PRIMARY KEY,
                system_name TEXT,
                projection_year INTEGER,
                projection_horizon INTEGER,
                vintage_date TEXT,
                source TEXT,
                notes TEXT,
                created_at TEXT
            )
        """)

        # Batting projections
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS raw_batting_projections (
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
                PRIMARY KEY (system_id, player_name, team, projection_season),
                FOREIGN KEY (system_id) REFERENCES projection_systems(system_id)
            )
        """)

        # Pitching projections
        self.conn.execute("""
            CREATE TABLE IF NOT EXISTS raw_pitching_projections (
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
                k_9 REAL,
                bb_9 REAL,
                hr_9 REAL,
                babip REAL,
                lob_pct REAL,
                gb_pct REAL,
                hr_fb REAL,
                era REAL,
                fip REAL,
                war REAL,
                -- Identifiers
                player_id TEXT,
                mlbam_id TEXT,
                -- Metadata
                created_at TEXT,
                PRIMARY KEY (system_id, player_name, team, projection_season),
                FOREIGN KEY (system_id) REFERENCES projection_systems(system_id)
            )
        """)

        self.conn.commit()
        print("✓ Created database tables")

    def load_metadata(self, metadata_path: Path):
        """Load projection system metadata."""

        with open(metadata_path) as f:
            metadata = json.load(f)

        systems_data = []
        for system in metadata['projection_systems']:
            systems_data.append({
                'system_id': system['system_id'],
                'system_name': system['system_name'],
                'projection_year': system['projection_year'],
                'projection_horizon': system['projection_horizon'],
                'vintage_date': system['vintage_date'],
                'source': system['source'],
                'notes': system.get('notes', ''),
                'created_at': datetime.now().isoformat()
            })

        systems_df = pd.DataFrame(systems_data)
        systems_df.to_sql('projection_systems', self.conn,
                         if_exists='replace', index=False)

        print(f"✓ Loaded {len(systems_data)} projection systems")
        return metadata

    def standardize_batting_columns(self, df: pd.DataFrame) -> pd.DataFrame:
        """Standardize FanGraphs batting column names."""

        # Column mapping from FanGraphs export to our schema
        column_map = {
            'Name': 'player_name',
            'Team': 'team',
            'G': 'g',
            'PA': 'pa',
            'AB': 'ab',
            'H': 'h',
            'HR': 'hr',
            'R': 'r',
            'RBI': 'rbi',
            'SB': 'sb',
            'BB%': 'bb_pct',
            'K%': 'k_pct',
            'AVG': 'avg',
            'OBP': 'obp',
            'SLG': 'slg',
            'wOBA': 'woba',
            'wRC+': 'wrc_plus',
            'BsR': 'bsr',
            'Off': 'off',
            'Def': 'def',
            'WAR': 'war',
            'PlayerId': 'player_id',
            'MLBAMID': 'mlbam_id'
        }

        # Select and rename columns
        available_cols = {k: v for k, v in column_map.items() if k in df.columns}
        df = df.rename(columns=available_cols)

        # Keep only columns we care about
        keep_cols = list(available_cols.values())
        df = df[[col for col in keep_cols if col in df.columns]]

        return df

    def standardize_pitching_columns(self, df: pd.DataFrame) -> pd.DataFrame:
        """Standardize FanGraphs pitching column names."""

        column_map = {
            'Name': 'player_name',
            'Team': 'team',
            'W': 'w',
            'L': 'l',
            'SV': 'sv',
            'G': 'g',
            'GS': 'gs',
            'IP': 'ip',
            'K/9': 'k_9',
            'BB/9': 'bb_9',
            'HR/9': 'hr_9',
            'BABIP': 'babip',
            'LOB%': 'lob_pct',
            'GB%': 'gb_pct',
            'HR/FB': 'hr_fb',
            'ERA': 'era',
            'FIP': 'fip',
            'WAR': 'war',
            'PlayerId': 'player_id',
            'MLBAMID': 'mlbam_id'
        }

        available_cols = {k: v for k, v in column_map.items() if k in df.columns}
        df = df.rename(columns=available_cols)

        keep_cols = list(available_cols.values())
        df = df[[col for col in keep_cols if col in df.columns]]

        return df

    def load_projection_file(self, filepath: Path, system_id: str,
                            player_type: str, projection_season: int):
        """Load a single projection CSV."""

        print(f"  Loading {filepath.name}...")

        # Read CSV
        df = pd.read_csv(filepath)

        # Standardize columns
        if player_type == 'batting':
            df = self.standardize_batting_columns(df)
        else:
            df = self.standardize_pitching_columns(df)

        # Add metadata columns
        df['system_id'] = system_id
        df['projection_season'] = projection_season
        df['created_at'] = datetime.now().isoformat()

        # Clean team names (handle FA, blank, etc.)
        df['team'] = df['team'].fillna('FA')
        df['team'] = df['team'].replace('', 'FA')
        df['team'] = df['team'].replace('- - -', 'FA')

        # Deduplicate on primary key columns
        df = df.drop_duplicates(subset=['system_id', 'player_name', 'team', 'projection_season'], keep='first')

        # Load to database
        table_name = f'raw_{player_type}_projections'
        df.to_sql(table_name, self.conn, if_exists='append', index=False)

        print(f"    ✓ Loaded {len(df)} {player_type} projections")

    def load_all_from_metadata(self, projections_dir: Path):
        """Load all projections defined in metadata.json."""

        metadata_path = projections_dir / 'metadata.json'
        metadata = self.load_metadata(metadata_path)

        for system in metadata['projection_systems']:
            system_id = system['system_id']
            files = system['files']

            print(f"\nLoading {system_id}...")

            # Handle single-year projections
            if 'batting' in files and 'pitching' in files:
                season = system['projection_year']

                bat_file = projections_dir / files['batting']
                self.load_projection_file(bat_file, system_id, 'batting', season)

                pit_file = projections_dir / files['pitching']
                self.load_projection_file(pit_file, system_id, 'pitching', season)

            # Handle multi-year projections (future feature)
            # This would parse files like 'batting_2026', 'batting_2027', etc.

        print("\n" + "=" * 80)
        print("Data loading complete!")
        print("=" * 80)

    def show_summary(self):
        """Show summary of loaded data."""

        print("\nDatabase Summary:")
        print("-" * 80)

        # Projection systems
        systems_df = pd.read_sql("SELECT * FROM projection_systems", self.conn)
        print(f"\nProjection Systems: {len(systems_df)}")
        print(systems_df[['system_id', 'system_name', 'projection_year', 'projection_horizon']])

        # Batting projections
        bat_count = pd.read_sql("""
            SELECT system_id, COUNT(*) as count
            FROM raw_batting_projections
            GROUP BY system_id
        """, self.conn)
        print(f"\nBatting Projections:")
        print(bat_count)

        # Pitching projections
        pit_count = pd.read_sql("""
            SELECT system_id, COUNT(*) as count
            FROM raw_pitching_projections
            GROUP BY system_id
        """, self.conn)
        print(f"\nPitching Projections:")
        print(pit_count)

        # Sample data
        print(f"\nSample Batting Projection (Steamer 2026):")
        sample = pd.read_sql("""
            SELECT player_name, team, war, hr, avg, wrc_plus
            FROM raw_batting_projections
            WHERE system_id = 'steamer_2026'
            ORDER BY war DESC
            LIMIT 5
        """, self.conn)
        print(sample)

    def close(self):
        """Close database connection."""
        self.conn.close()


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("Projection Data Loader")
    print("=" * 80)

    # Paths
    project_root = Path(__file__).parent.parent.parent
    db_path = project_root / 'baseball.db'
    projections_dir = project_root / 'data' / 'raw' / 'projections'

    # Initialize loader
    loader = ProjectionLoader(str(db_path))

    # Create tables (recreate to avoid duplicates)
    loader.create_tables(recreate=True)

    # Load all projection data
    loader.load_all_from_metadata(projections_dir)

    # Show summary
    loader.show_summary()

    # Close connection
    loader.close()

    print(f"\n✓ Database ready at: {db_path}")
    print("✓ Next step: Run dbt models with: uv run dbt run --project-dir baseball_dbt --profiles-dir .")


if __name__ == "__main__":
    main()
