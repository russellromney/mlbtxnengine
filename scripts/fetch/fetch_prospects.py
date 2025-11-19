"""
Fetch prospect rankings from MLB Stats API.

Uses the official MLB Stats API to get historical prospect rankings.
API Docs: https://github.com/MajorLeagueBaseball/google-cloud-mlb-hackathon
"""

import sys
from pathlib import Path
import json
import time
import requests

sys.path.append(str(Path(__file__).parent.parent))

from utils.scraper import WebScraper


class ProspectFetcher(WebScraper):
    """Fetcher for MLB Stats API prospect data."""

    def __init__(self):
        super().__init__(delay=0.5)
        self.base_url = "https://statsapi.mlb.com/api/v1"

    def fetch_prospects_year(self, year: int) -> dict:
        """
        Fetch prospect rankings for a specific year.

        Args:
            year: Draft year (e.g., 2024)

        Returns:
            Dict with prospect data
        """
        url = f"{self.base_url}/draft/prospects/{year}"

        try:
            response = self.get(url)
            data = response.json()

            prospects = data.get('prospects', [])
            print(f"  ✓ {year}: {len(prospects)} prospects")

            return {
                'year': year,
                'prospects': prospects
            }

        except Exception as e:
            print(f"  ✗ {year}: Error - {e}")
            return None

    def parse_prospect_data(self, year_data: dict) -> list:
        """
        Parse prospect JSON into flat records for database.

        Args:
            year_data: Raw API response

        Returns:
            List of prospect dicts
        """
        if not year_data or 'prospects' not in year_data:
            return []

        year = year_data['year']
        prospects = year_data['prospects']

        records = []
        for prospect in prospects:
            person = prospect.get('person', {})
            team = prospect.get('team', {})

            record = {
                'prospect_id': person.get('id'),
                'player_name': person.get('fullName'),
                'mlbam_id': person.get('id'),
                'rank': prospect.get('rank'),
                'team_code': team.get('abbreviation'),
                'team_name': team.get('name'),
                'position': prospect.get('primaryPosition', {}).get('abbreviation'),
                'year': year,
                'source': 'mlb_pipeline',
                # Scouting grades (20-80 scale)
                'hit_grade': prospect.get('hitGrade'),
                'power_grade': prospect.get('powerGrade'),
                'run_grade': prospect.get('runGrade'),
                'field_grade': prospect.get('fieldGrade'),
                'arm_grade': prospect.get('armGrade'),
                'overall_grade': prospect.get('overallGrade'),
                # Additional info
                'eta': prospect.get('eta'),
                'school': prospect.get('school', {}).get('name'),
                'is_drafted': prospect.get('isDrafted', False),
                'birth_date': person.get('birthDate'),
                'height': person.get('height'),
                'weight': person.get('weight'),
                'bats': person.get('batSide', {}).get('code'),
                'throws': person.get('pitchHand', {}).get('code'),
            }

            records.append(record)

        return records

    def fetch_all_years(self, start_year: int = 2015, end_year: int = 2024) -> list:
        """
        Fetch prospect rankings for multiple years.

        Args:
            start_year: First year to fetch
            end_year: Last year to fetch

        Returns:
            List of all prospect records
        """
        print(f"\nFetching prospect rankings {start_year}-{end_year}...")
        print("=" * 80)

        all_records = []

        for year in range(start_year, end_year + 1):
            year_data = self.fetch_prospects_year(year)

            if year_data:
                records = self.parse_prospect_data(year_data)
                all_records.extend(records)

        print("\n" + "=" * 80)
        print(f"Total prospects fetched: {len(all_records)}")

        return all_records


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("MLB Prospect Rankings Fetcher")
    print("=" * 80)

    fetcher = ProspectFetcher()

    # Fetch historical prospect rankings
    # Note: API availability may vary by year
    prospects = fetcher.fetch_all_years(start_year=2015, end_year=2024)

    if prospects:
        # Save to JSON
        output_dir = Path(__file__).parent.parent.parent / 'data' / 'raw' / 'prospects'
        output_dir.mkdir(parents=True, exist_ok=True)

        output_file = output_dir / 'mlb_prospects_2015_2024.json'
        with open(output_file, 'w') as f:
            json.dump(prospects, f, indent=2)

        print(f"\n✓ Saved {len(prospects)} prospect records to {output_file}")

        # Show sample - top prospects by year
        print(f"\nSample: Top prospect each year:")
        top_by_year = {}
        for p in prospects:
            if p['rank'] == 1:
                year = p['year']
                if year not in top_by_year:
                    top_by_year[year] = p

        for year in sorted(top_by_year.keys()):
            p = top_by_year[year]
            print(f"  {year}: #{p['rank']:3} {p['player_name']:25} {p['team_code'] or 'N/A':4} {p['position'] or 'N/A':3} (Overall: {p['overall_grade'] or 'N/A'})")

        # Show Mariners prospects
        print(f"\nMariners prospects (all years, top 100):")
        mariners_prospects = [p for p in prospects if p['team_code'] == 'SEA' and p['rank'] <= 100]
        mariners_prospects.sort(key=lambda x: (x['year'], x['rank']))

        for p in mariners_prospects[:20]:
            print(f"  {p['year']}: #{p['rank']:3} {p['player_name']:25} {p['position']:3} (Overall: {p['overall_grade'] or 'N/A'})")

    else:
        print("\n✗ No prospects fetched")


if __name__ == "__main__":
    main()
