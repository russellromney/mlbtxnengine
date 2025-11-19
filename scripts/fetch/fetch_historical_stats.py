"""
Fetch historical MLB stats using pybaseball.
"""

import sys
from pathlib import Path
import pandas as pd

sys.path.append(str(Path(__file__).parent.parent))

# Disable pybaseball cache warnings
import warnings
warnings.filterwarnings('ignore')


def fetch_batting_stats(start_year: int = 2017, end_year: int = 2025):
    """Fetch batting stats for multiple seasons."""
    try:
        from pybaseball import batting_stats
    except ImportError:
        print("Error: pybaseball not installed")
        print("Run: uv pip install pybaseball")
        return None

    print(f"\nFetching batting stats {start_year}-{end_year}...")
    print("=" * 80)

    all_batting = []

    for year in range(start_year, end_year + 1):
        print(f"  Fetching {year} batting...", end=" ")
        try:
            df = batting_stats(year, qual=0)  # qual=0 gets all players
            df['season'] = year
            all_batting.append(df)
            print(f"✓ {len(df)} players")
        except Exception as e:
            print(f"✗ Error: {e}")

    if all_batting:
        combined = pd.concat(all_batting, ignore_index=True)
        print(f"\n✓ Total batting records: {len(combined)}")
        return combined

    return None


def fetch_pitching_stats(start_year: int = 2017, end_year: int = 2025):
    """Fetch pitching stats for multiple seasons."""
    try:
        from pybaseball import pitching_stats
    except ImportError:
        print("Error: pybaseball not installed")
        return None

    print(f"\nFetching pitching stats {start_year}-{end_year}...")
    print("=" * 80)

    all_pitching = []

    for year in range(start_year, end_year + 1):
        print(f"  Fetching {year} pitching...", end=" ")
        try:
            df = pitching_stats(year, qual=0)  # qual=0 gets all players
            df['season'] = year
            all_pitching.append(df)
            print(f"✓ {len(df)} players")
        except Exception as e:
            print(f"✗ Error: {e}")

    if all_pitching:
        combined = pd.concat(all_pitching, ignore_index=True)
        print(f"\n✓ Total pitching records: {len(combined)}")
        return combined

    return None


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("Historical MLB Stats Fetcher (pybaseball)")
    print("=" * 80)

    # Fetch batting
    batting = fetch_batting_stats(2017, 2025)

    # Fetch pitching
    pitching = fetch_pitching_stats(2017, 2025)

    # Save to CSV
    output_dir = Path(__file__).parent.parent.parent / 'data' / 'raw' / 'historical_stats'
    output_dir.mkdir(parents=True, exist_ok=True)

    if batting is not None:
        batting_file = output_dir / 'batting_stats_2017_2025.csv'
        batting.to_csv(batting_file, index=False)
        print(f"\n✓ Saved batting stats to {batting_file}")
        print(f"  Columns: {', '.join(batting.columns[:10])}...")
        print(f"  Sample player: {batting.iloc[0]['Name']} ({batting.iloc[0]['season']}) - {batting.iloc[0]['WAR']:.1f} WAR")

    if pitching is not None:
        pitching_file = output_dir / 'pitching_stats_2017_2025.csv'
        pitching.to_csv(pitching_file, index=False)
        print(f"\n✓ Saved pitching stats to {pitching_file}")
        print(f"  Columns: {', '.join(pitching.columns[:10])}...")
        print(f"  Sample player: {pitching.iloc[0]['Name']} ({pitching.iloc[0]['season']}) - {pitching.iloc[0]['WAR']:.1f} WAR")

    print("\n" + "=" * 80)
    print("Next: Load into database with scripts/process/load_historical_stats.py")
    print("=" * 80)


if __name__ == "__main__":
    main()
