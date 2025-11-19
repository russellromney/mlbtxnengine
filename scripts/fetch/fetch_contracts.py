"""
Fetch contract/salary data from FanGraphs API for all teams.

Uses the internal FanGraphs API endpoint that powers their payroll pages.
"""

import sys
from pathlib import Path
import json
import time

sys.path.append(str(Path(__file__).parent.parent))

from utils.scraper import WebScraper, TEAM_CODES, FANGRAPHS_TEAM_URLS


# Team ID mapping (from FanGraphs API discovery)
FANGRAPHS_TEAM_IDS = {
    'LAA': 1,   # Mike Trout
    'BAL': 2,   # Tyler O'Neill
    'BOS': 3,   # Trevor Story
    'CHW': 4,   # Luis Robert Jr.
    'CLE': 5,   # José Ramírez
    'DET': 6,   # Javier Báez
    'KC': 7,    # Bobby Witt Jr.
    'MIN': 8,   # Pablo López
    'NYY': 9,   # Aaron Judge
    'OAK': 10,  # Brent Rooker
    'SEA': 11,  # Luis Castillo, Josh Naylor
    'TB': 12,   # Wander Franco
    'TEX': 13,  # Jacob deGrom
    'TOR': 14,  # Vladimir Guerrero Jr.
    'ARI': 15,  # Corbin Burnes
    'ATL': 16,  # Austin Riley
    'CHC': 17,  # Dansby Swanson
    'CIN': 18,  # Ke'Bryan Hayes
    'COL': 19,  # Kris Bryant
    'MIA': 20,  # Sandy Alcantara
    'HOU': 21,  # Jose Altuve
    'LAD': 22,  # Shohei Ohtani
    'MIL': 23,  # Christian Yelich
    'WSH': 24,  # Stephen Strasburg
    'NYM': 25,  # Juan Soto
    'PHI': 26,  # Zack Wheeler
    'PIT': 27,  # Mitch Keller
    'STL': 28,  # Nolan Arenado
    'SD': 29,   # Manny Machado
    'SF': 30,   # Rafael Devers (???), Willy Adames
}


class ContractFetcher(WebScraper):
    """Fetcher for FanGraphs contract/salary data."""

    def __init__(self):
        super().__init__(delay=1.0)

        # Add cookies from your browser session
        # These may be needed for authentication
        self.session.headers.update({
            'accept': 'application/json, text/plain, */*',
            'accept-language': 'en-US,en;q=0.9',
            'referer': 'https://www.fangraphs.com/roster-resource/payroll/',
            'sec-fetch-dest': 'empty',
            'sec-fetch-mode': 'cors',
            'sec-fetch-site': 'same-origin',
        })

    def fetch_team_contracts(self, team_code: str, team_id: int, season: int = 2026) -> dict:
        """
        Fetch contracts for a single team.

        Args:
            team_code: Team abbreviation (e.g., 'SEA')
            team_id: FanGraphs team ID
            season: Target season

        Returns:
            Dict with contract data
        """
        url = f"https://www.fangraphs.com/api/contracts/team-2020"
        params = {
            'teamid': team_id,
            'season': season
        }

        try:
            response = self.get(url, params)
            data = response.json()

            print(f"  ✓ {team_code}: {len(data.get('players', []))} players")
            return {
                'team_code': team_code,
                'team_id': team_id,
                'season': season,
                'data': data
            }

        except Exception as e:
            print(f"  ✗ {team_code}: Error - {e}")
            return None

    def parse_contract_data(self, team_data: dict) -> list:
        """
        Parse contract JSON into flat records for database.

        Args:
            team_data: Raw API response

        Returns:
            List of player contract dicts
        """
        if not team_data or 'data' not in team_data:
            return []

        team_code = team_data['team_code']
        season = team_data['season']
        players_data = team_data['data'].get('players', [])

        records = []
        for player in players_data:
            summary = player.get('contractSummary', {})

            # Find the specific year's salary
            contract_years = player.get('contractYears', [])
            season_data = next(
                (y for y in contract_years if y.get('Season') == season),
                {}
            )

            record = {
                'player_id': summary.get('playerId'),
                'mlbam_id': summary.get('MLBAMID'),
                'player_name': summary.get('playerName'),
                'team_code': team_code,
                'season': season,
                # Contract summary
                'contract_type': summary.get('ContractType'),
                'years_total': summary.get('YearsTotal'),
                'contract_total': summary.get('ContractTotal'),
                'aav': summary.get('AAV'),
                'start_season': summary.get('startSeason'),
                'end_season': summary.get('endSeason'),
                # Specific season
                'salary_2026': season_data.get('Salary'),
                'salary_type': season_data.get('Type'),
                # Options and status
                'has_club_option': summary.get('hasClubOption'),
                'has_player_option': summary.get('hasMutualOption'),
                'has_vesting_option': summary.get('hasVestingOption'),
                'is_free_agent': summary.get('hasFreeAgent'),
                # Player info
                'age': summary.get('age'),
                'service_time': summary.get('servicetime'),
            }

            records.append(record)

        return records

    def fetch_all_teams(self, season: int = 2026) -> list:
        """
        Fetch contracts for all 30 MLB teams.

        Args:
            season: Target season

        Returns:
            List of all player contract records
        """
        print(f"\nFetching {season} contracts for all teams...")
        print("=" * 80)

        all_records = []

        for team_code in sorted(TEAM_CODES.keys()):
            team_id = FANGRAPHS_TEAM_IDS.get(team_code)

            if not team_id:
                print(f"  ⚠ {team_code}: No team ID mapping")
                continue

            team_data = self.fetch_team_contracts(team_code, team_id, season)

            if team_data:
                records = self.parse_contract_data(team_data)
                all_records.extend(records)

        print("\n" + "=" * 80)
        print(f"Total contracts fetched: {len(all_records)}")

        return all_records


def main():
    """Main execution."""

    print("\n" + "=" * 80)
    print("FanGraphs Contract Data Fetcher")
    print("=" * 80)

    fetcher = ContractFetcher()

    # Fetch all team contracts
    contracts = fetcher.fetch_all_teams(season=2026)

    if contracts:
        # Save to JSON
        output_dir = Path(__file__).parent.parent.parent / 'data' / 'raw' / 'contracts'
        output_dir.mkdir(parents=True, exist_ok=True)

        output_file = output_dir / 'contracts_2026.json'
        with open(output_file, 'w') as f:
            json.dump(contracts, f, indent=2)

        print(f"\n✓ Saved {len(contracts)} contracts to {output_file}")

        # Show sample
        print(f"\nSample contracts:")
        for contract in sorted(contracts, key=lambda x: x.get('salary_2026', 0) or 0, reverse=True)[:5]:
            print(f"  {contract['player_name']:20} {contract['team_code']:4} ${contract['salary_2026']:>12,.0f}")

    else:
        print("\n✗ No contracts fetched")


if __name__ == "__main__":
    main()
