"""
Comprehensive data fetcher for MLB data.

Uses multiple sources:
- pybaseball for projections and stats
- FanGraphs for salary data
- Direct scraping for prospects and free agents
"""

import sys
from pathlib import Path
import pandas as pd
from datetime import datetime

sys.path.append(str(Path(__file__).parent.parent))

from utils.scraper import WebScraper, TEAM_CODES


class MLBDataFetcher:
    """Main data fetching orchestrator."""

    def __init__(self):
        self.data_dir = Path(__file__).parent.parent.parent / 'data' / 'raw'
        self.data_dir.mkdir(parents=True, exist_ok=True)

    def fetch_projections(self, year: int = 2026):
        """
        Fetch Steamer projections using pybaseball.

        Args:
            year: Projection year
        """
        print(f"\nFetching {year} Steamer projections...")
        print("=" * 80)

        try:
            from pybaseball import steamer_pitching, steamer_batting

            # Batting projections
            print("Fetching batting projections...")
            batting = steamer_batting(year)
            batting_path = self.data_dir / 'raw_batting_projections.csv'
            batting.to_csv(batting_path, index=False)
            print(f"✓ Saved {len(batting)} batting projections to {batting_path}")

            # Pitching projections
            print("Fetching pitching projections...")
            pitching = steamer_pitching(year)
            pitching_path = self.data_dir / 'raw_pitching_projections.csv'
            pitching.to_csv(pitching_path, index=False)
            print(f"✓ Saved {len(pitching)} pitching projections to {pitching_path}")

            return True

        except Exception as e:
            print(f"✗ Error fetching projections: {e}")
            print("\nNote: pybaseball may not have 2026 projections yet.")
            print("Fallback: Manual export from FanGraphs")
            print("  Batting: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer")
            print("  Pitching: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer")
            return False

    def fetch_rosters_from_fangraphs(self):
        """
        Scrape current rosters from FanGraphs depth charts.
        """
        print("\nFetching rosters from FanGraphs...")
        print("=" * 80)

        scraper = WebScraper(delay=2.0)
        all_players = []

        for team_code, team_name in TEAM_CODES.items():
            print(f"Fetching {team_name} ({team_code})...")

            try:
                # FanGraphs depth chart URL
                url = f"https://www.fangraphs.com/roster-resource/depth-chart/{team_code.lower()}"
                soup = scraper.get_soup(url)

                # Note: This requires parsing the depth chart HTML
                # For now, we'll just note the structure
                print(f"  Note: Depth chart page accessed for {team_name}")

            except Exception as e:
                print(f"  Error: {e}")

        print("\nNote: FanGraphs depth charts require complex HTML parsing")
        print("Better approach: Use MLB Stats API or manual export")

        return False

    def fetch_salaries_from_fangraphs(self):
        """
        Scrape salary data from FanGraphs.
        """
        print("\nFetching salary data from FanGraphs...")
        print("=" * 80)

        from utils.scraper import FANGRAPHS_TEAM_URLS

        scraper = WebScraper(delay=3.0)
        all_salaries = []

        for team_code, fg_team in FANGRAPHS_TEAM_URLS.items():
            team_name = TEAM_CODES[team_code]
            print(f"Fetching {team_name} ({team_code})...")

            try:
                url = f"https://www.fangraphs.com/roster-resource/payroll/{fg_team}"
                soup = scraper.get_soup(url)

                # Look for salary table
                # This is a placeholder - actual scraping would parse the table
                print(f"  Accessed payroll page for {team_name}")

                # In a real implementation, we'd parse the HTML table here

            except Exception as e:
                print(f"  Error: {e}")

        print("\nNote: FanGraphs payroll pages require HTML table parsing")
        print("Consider: Manual export or use Spotrac API if available")

        return False

    def create_manual_instructions(self):
        """
        Create instructions file for manual data collection.
        """
        instructions_path = self.data_dir.parent.parent / 'MANUAL_DATA_COLLECTION.md'

        content = """# Manual Data Collection Instructions

## Required Files

All files should be saved to `data/raw/` directory.

## 1. Player Projections (CRITICAL)

### Batting Projections
1. Visit: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer
2. At bottom of page, click "Export Data"
3. Save as: `data/raw/raw_batting_projections.csv`

### Pitching Projections
1. Visit: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer
2. At bottom of page, click "Export Data"
3. Save as: `data/raw/raw_pitching_projections.csv`

## 2. Team Rosters (HIGH PRIORITY)

For each team, visit FanGraphs depth chart and note 40-man roster.

**Shortcut**: Use MLB.com rosters
1. Visit: https://www.mlb.com/team/roster/40-man
2. Manually compile into CSV with columns:
   - player_name, team_code, position, age, bats, throws

Or use a roster export tool if available.

## 3. Salary/Contract Data (HIGH PRIORITY)

### Option A: FanGraphs (per team)
1. Visit: https://www.fangraphs.com/roster-resource/payroll/[team]
2. Copy table data for each team
3. Compile into CSV

### Option B: Spotrac
1. Visit: https://www.spotrac.com/mlb/payroll/
2. Export data if available

Required columns:
- player_name, team_code, salary_2026, years_remaining, aav

## 4. Prospect Rankings (MEDIUM PRIORITY)

### FanGraphs The Board
1. Visit: https://www.fangraphs.com/prospects/the-board
2. Export top prospects (filter by team if needed)
3. Save as: `data/raw/raw_prospects_fangraphs.csv`

### MLB Pipeline
1. Visit each team page: https://www.mlb.com/prospects/[team]
2. Compile top 30 per team
3. Save as: `data/raw/raw_prospects_pipeline.csv`

## 5. Free Agent Market (MEDIUM PRIORITY)

1. Visit: https://www.mlbtraderumors.com/2025/10/2025-26-mlb-free-agents.html
2. Copy free agent list
3. Compile into CSV with columns:
   - player_name, position, age

## After Collection

Once you have the CSV files in `data/raw/`, run:

```bash
uv run python scripts/process/load_to_sqlite.py
uv run dbt run
```

This will load the data into SQLite and run all transformations.
"""

        with open(instructions_path, 'w') as f:
            f.write(content)

        print(f"\n✓ Created manual collection instructions: {instructions_path}")


def main():
    """Main execution."""

    fetcher = MLBDataFetcher()

    print("\n" + "=" * 80)
    print("MLB Data Fetcher")
    print("=" * 80)

    # Try automated fetching
    print("\nAttempting automated data collection...")

    success = fetcher.fetch_projections(2026)

    if not success:
        print("\n" + "=" * 80)
        print("Automated fetching incomplete. Creating manual instructions...")
        print("=" * 80)
        fetcher.create_manual_instructions()

    print("\n" + "=" * 80)
    print("Next Steps:")
    print("=" * 80)
    print("1. Check data/raw/ for any successfully fetched files")
    print("2. Follow MANUAL_DATA_COLLECTION.md for remaining data")
    print("3. Once data is collected, run: uv run python scripts/process/load_to_sqlite.py")
    print("=" * 80)


if __name__ == "__main__":
    main()
