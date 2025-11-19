"""
Fetch current MLB rosters using MLB Stats API.

The MLB Stats API is free and provides comprehensive roster data.
API Documentation: https://github.com/toddrob99/MLB-StatsAPI
"""

import sys
from pathlib import Path
import json

sys.path.append(str(Path(__file__).parent.parent))

from utils.scraper import WebScraper, save_to_csv, TEAM_CODES


class MLBStatsAPI(WebScraper):
    """Fetcher for MLB Stats API data."""

    BASE_URL = "https://statsapi.mlb.com/api/v1"

    def get_all_teams(self) -> list:
        """
        Get all MLB team IDs and metadata.

        Returns:
            List of team dicts with id, name, abbreviation
        """
        print("Fetching team list from MLB Stats API...")

        url = f"{self.BASE_URL}/teams"
        params = {
            'sportId': 1,  # MLB
            'season': 2025
        }

        try:
            response = self.get(url, params)
            data = response.json()

            teams = []
            for team in data.get('teams', []):
                teams.append({
                    'team_id': team['id'],
                    'team_name': team['name'],
                    'team_code': team['abbreviation'],
                    'division': team.get('division', {}).get('name', ''),
                    'league': team.get('league', {}).get('name', '')
                })

            print(f"Found {len(teams)} teams")
            return teams

        except Exception as e:
            print(f"Error fetching teams: {e}")
            return []

    def get_team_roster(self, team_id: int, season: int = 2025) -> list:
        """
        Get 40-man roster for a team.

        Args:
            team_id: MLB team ID
            season: Season year

        Returns:
            List of player dicts
        """
        url = f"{self.BASE_URL}/teams/{team_id}/roster"
        params = {
            'rosterType': 'fullRoster',  # 40-man roster
            'season': season
        }

        try:
            response = self.get(url, params)
            data = response.json()

            players = []
            for player_data in data.get('roster', []):
                person = player_data.get('person', {})
                position = player_data.get('position', {})

                # Get additional player details
                player_id = person.get('id')
                player_details = self.get_player_details(player_id)

                players.append({
                    'mlb_id': player_id,
                    'player_name': person.get('fullName', ''),
                    'position': position.get('abbreviation', ''),
                    'jersey_number': player_data.get('jerseyNumber', ''),
                    'status': player_data.get('status', {}).get('description', ''),
                    'age': player_details.get('age'),
                    'bats': player_details.get('bats'),
                    'throws': player_details.get('throws'),
                    'mlb_debut': player_details.get('mlb_debut')
                })

            return players

        except Exception as e:
            print(f"Error fetching roster for team {team_id}: {e}")
            return []

    def get_player_details(self, player_id: int) -> dict:
        """
        Get detailed player information.

        Args:
            player_id: MLB player ID

        Returns:
            Dict with player details
        """
        url = f"{self.BASE_URL}/people/{player_id}"

        try:
            response = self.get(url)
            data = response.json()

            person = data.get('people', [{}])[0]

            return {
                'age': person.get('currentAge'),
                'bats': person.get('batSide', {}).get('code', ''),
                'throws': person.get('pitchHand', {}).get('code', ''),
                'mlb_debut': person.get('mlbDebutDate', ''),
                'birth_date': person.get('birthDate', ''),
                'height': person.get('height', ''),
                'weight': person.get('weight', '')
            }

        except Exception as e:
            print(f"Error fetching player details for {player_id}: {e}")
            return {}

    def fetch_all_rosters(self, season: int = 2025) -> list:
        """
        Fetch rosters for all MLB teams.

        Args:
            season: Season year

        Returns:
            List of all players across all teams
        """
        print(f"\nFetching rosters for {season} season...")
        print("=" * 80)

        teams = self.get_all_teams()
        all_players = []

        for team in teams:
            team_id = team['team_id']
            team_code = team['team_code']
            team_name = team['team_name']

            print(f"\nFetching roster for {team_name} ({team_code})...")

            roster = self.get_team_roster(team_id, season)

            # Add team info to each player
            for player in roster:
                player['team_id'] = team_id
                player['team_code'] = team_code
                player['team_name'] = team_name

            all_players.extend(roster)
            print(f"  Found {len(roster)} players")

        print("\n" + "=" * 80)
        print(f"Total players fetched: {len(all_players)}")

        return all_players


def main():
    """Main execution function."""

    api = MLBStatsAPI(delay=0.5)  # MLB API is pretty permissive

    # Fetch all rosters
    all_players = api.fetch_all_rosters(season=2025)

    # Save to CSV
    if all_players:
        output_path = Path(__file__).parent.parent.parent / 'data' / 'raw' / 'raw_rosters.csv'

        fieldnames = [
            'mlb_id', 'player_name', 'team_code', 'team_name',
            'position', 'jersey_number', 'status',
            'age', 'bats', 'throws', 'mlb_debut', 'birth_date',
            'height', 'weight'
        ]

        save_to_csv(all_players, output_path, fieldnames)

        print(f"\n✓ Saved roster data to {output_path}")
        print(f"✓ Ready to load into SQLite as seed data")
    else:
        print("\n✗ No roster data fetched")


if __name__ == "__main__":
    main()
