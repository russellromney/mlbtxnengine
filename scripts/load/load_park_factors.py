#!/usr/bin/env python3
"""
Load FanGraphs park factors CSVs into SQLite database.

Park factors are indexed to 100 (neutral park).
- > 100 = park favors that outcome
- < 100 = park suppresses that outcome

We have data from 2016-2025 for all teams.
"""

import sqlite3
import pandas as pd
from pathlib import Path

# Database connection
DB_PATH = Path(__file__).parent.parent.parent / "baseball.db"
DATA_DIR = Path(__file__).parent.parent.parent

def load_park_factors():
    """Load all park factors CSVs into raw_park_factors table."""

    conn = sqlite3.connect(DB_PATH)

    # Find all park factors CSV files
    park_files = sorted(DATA_DIR.glob("fg park factors *.csv"))

    if not park_files:
        print("No park factors CSV files found!")
        return

    print(f"Found {len(park_files)} park factors files")

    # Load and combine all years
    all_data = []
    for file_path in park_files:
        print(f"Loading {file_path.name}...")
        df = pd.read_csv(file_path)
        all_data.append(df)

    # Combine all years
    combined_df = pd.concat(all_data, ignore_index=True)

    print(f"\nLoaded {len(combined_df)} team-season records")
    print(f"Years: {sorted(combined_df['Season'].unique())}")
    print(f"Teams: {len(combined_df['Team'].unique())}")

    # Rename columns for SQLite compatibility (spaces to underscores)
    combined_df.columns = [col.replace(' ', '_').replace('(', '').replace(')', '') for col in combined_df.columns]

    # Write to database
    combined_df.to_sql('raw_park_factors', conn, if_exists='replace', index=False)

    print(f"\n✅ Loaded park factors into raw_park_factors table")

    # Show sample
    sample = pd.read_sql("SELECT * FROM raw_park_factors WHERE Season = 2024 ORDER BY Team LIMIT 5", conn)
    print("\nSample (2024):")
    print(sample[['Season', 'Team', 'Basic_5yr', 'HR', 'FIP']].to_string(index=False))

    conn.close()

if __name__ == "__main__":
    load_park_factors()
