"""
Discover correct FanGraphs team IDs by testing the API.
"""

import requests
import time

def get_team_from_id(team_id: int, season: int = 2026):
    """Test a team ID and return sample players."""
    url = f"https://www.fangraphs.com/api/contracts/team-2020"
    params = {'teamid': team_id, 'season': season}

    try:
        response = requests.get(url, params=params, timeout=10)
        data = response.json()
        players = data.get('players', [])

        if not players:
            return None

        # Get first few player names
        player_names = [p['contractSummary']['playerName'] for p in players[:3]]

        return {
            'team_id': team_id,
            'player_count': len(players),
            'sample_players': player_names
        }
    except Exception as e:
        print(f"Error with team ID {team_id}: {e}")
        return None

def main():
    """Test all possible team IDs."""
    print("Discovering FanGraphs Team IDs...")
    print("=" * 80)

    results = []

    for team_id in range(1, 31):
        print(f"Testing team ID {team_id}...", end=" ")
        team_info = get_team_from_id(team_id)

        if team_info:
            results.append(team_info)
            print(f"✓ {team_info['player_count']} players - {', '.join(team_info['sample_players'][:2])}")
        else:
            print("✗ No data")

        time.sleep(0.5)  # Rate limiting

    print("\n" + "=" * 80)
    print("Summary:")
    print("=" * 80)

    for r in results:
        print(f"Team ID {r['team_id']:2d}: {r['player_count']:2d} players - {', '.join(r['sample_players'][:2])}")

if __name__ == "__main__":
    main()
