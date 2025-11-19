"""
Fetch 2026 player projections from FanGraphs.

This script fetches Steamer projections for hitters and pitchers.
"""

import sys
from pathlib import Path

# Add parent directory to path for imports
sys.path.append(str(Path(__file__).parent.parent))

from utils.scraper import WebScraper, save_to_csv
import pandas as pd


class FanGraphsProjectionsFetcher(WebScraper):
    """Fetcher for FanGraphs projection data."""

    BASE_URL = "https://www.fangraphs.com/api/projections"

    def fetch_batting_projections(self, year: int = 2026) -> list:
        """
        Fetch batting projections.

        Args:
            year: Projection year (default 2026)

        Returns:
            List of player projection dicts
        """
        print(f"Fetching {year} batting projections from FanGraphs...")

        # FanGraphs projections URL format
        # This may need adjustment based on actual API/page structure
        url = "https://www.fangraphs.com/projections.aspx"
        params = {
            'pos': 'all',
            'stats': 'bat',
            'type': 'steamer',
            'team': '0',
            'lg': 'all',
            'players': '0',
            'season': str(year)
        }

        try:
            soup = self.get_soup(url, params)

            # Note: FanGraphs uses dynamic tables, may need different approach
            # This is a placeholder - will likely need to:
            # 1. Use Selenium for dynamic content
            # 2. Or find a direct API endpoint
            # 3. Or export CSV manually and process

            print("Note: FanGraphs projections may require manual export")
            print(f"URL: {url}")
            print("Please visit the URL and export data to CSV")

            return []

        except Exception as e:
            print(f"Error fetching batting projections: {e}")
            return []

    def fetch_pitching_projections(self, year: int = 2026) -> list:
        """
        Fetch pitching projections.

        Args:
            year: Projection year (default 2026)

        Returns:
            List of player projection dicts
        """
        print(f"Fetching {year} pitching projections from FanGraphs...")

        url = "https://www.fangraphs.com/projections.aspx"
        params = {
            'pos': 'all',
            'stats': 'pit',
            'type': 'steamer',
            'team': '0',
            'lg': 'all',
            'players': '0',
            'season': str(year)
        }

        try:
            soup = self.get_soup(url, params)

            print("Note: FanGraphs projections may require manual export")
            print(f"URL: {url}")
            print("Please visit the URL and export data to CSV")

            return []

        except Exception as e:
            print(f"Error fetching pitching projections: {e}")
            return []

    def process_manual_export(self, csv_path: Path, player_type: str) -> list:
        """
        Process manually exported FanGraphs CSV.

        Args:
            csv_path: Path to exported CSV
            player_type: 'batting' or 'pitching'

        Returns:
            Cleaned list of player dicts
        """
        print(f"Processing manual export from {csv_path}")

        df = pd.read_csv(csv_path)

        if player_type == 'batting':
            # Keep relevant batting columns
            columns_to_keep = [
                'Name', 'Team', 'G', 'PA', 'AB', 'H', 'HR', 'R', 'RBI', 'SB',
                'BB%', 'K%', 'AVG', 'OBP', 'SLG', 'wOBA', 'wRC+', 'BsR', 'Off',
                'Def', 'WAR'
            ]
        else:  # pitching
            columns_to_keep = [
                'Name', 'Team', 'W', 'L', 'SV', 'G', 'GS', 'IP', 'K/9', 'BB/9',
                'HR/9', 'BABIP', 'LOB%', 'GB%', 'HR/FB', 'ERA', 'FIP', 'xFIP',
                'WAR'
            ]

        # Keep only columns that exist in the CSV
        columns_to_keep = [c for c in columns_to_keep if c in df.columns]
        df = df[columns_to_keep]

        # Convert to dict
        records = df.to_dict('records')

        print(f"Processed {len(records)} {player_type} projections")
        return records


def main():
    """Main execution function."""
    fetcher = FanGraphsProjectionsFetcher(delay=3.0)

    # Define output paths
    data_dir = Path(__file__).parent.parent.parent / 'data' / 'raw'

    print("=" * 80)
    print("FanGraphs Projections Fetcher")
    print("=" * 80)
    print()
    print("FanGraphs projections require manual export:")
    print()
    print("1. Batting Projections:")
    print("   URL: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer")
    print("   Click 'Export Data' and save as 'batting_projections_2026.csv'")
    print()
    print("2. Pitching Projections:")
    print("   URL: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer")
    print("   Click 'Export Data' and save as 'pitching_projections_2026.csv'")
    print()
    print(f"Save files to: {data_dir}")
    print()
    print("After downloading, run:")
    print("  python scripts/process/process_projections.py")
    print()


if __name__ == "__main__":
    main()
