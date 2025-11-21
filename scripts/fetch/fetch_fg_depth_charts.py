"""
Fetch depth chart and roster data from FanGraphs RosterResource API.

This script fetches comprehensive roster data including:
- Depth charts (role/position)
- Player projections (Steamer)
- Roster mechanics (options, service time, 40-man status)
- Contact quality metrics (exit velocity, barrel rate, hard-hit rate)
- Injury tracking

API Endpoint: https://www.fangraphs.com/api/depth-charts/roster
Authentication: Requires FanGraphs cookies (premium membership or logged-in session)
"""

import sys
from pathlib import Path
import json
import os
import time

sys.path.append(str(Path(__file__).parent.parent))

from utils.scraper import WebScraper


class FanGraphsDepthChartAPI(WebScraper):
    """Fetcher for FanGraphs RosterResource depth chart API."""

    BASE_URL = "https://www.fangraphs.com/api/depth-charts"

    def __init__(self, cookies: str = None, delay: float = 2.0):
        """
        Initialize FanGraphs API fetcher.

        Args:
            cookies: FanGraphs cookie string (required for API access)
            delay: Seconds to wait between requests (default 2.0)
        """
        super().__init__(delay=delay)

        # Update headers for FanGraphs API
        self.session.headers.update({
            'accept': 'application/json, text/plain, */*',
            'accept-language': 'en-US,en;q=0.9',
            'cache-control': 'no-cache',
            'pragma': 'no-cache',
            'referer': 'https://www.fangraphs.com/roster-resource/depth-charts',
            'sec-fetch-dest': 'empty',
            'sec-fetch-mode': 'cors',
            'sec-fetch-site': 'same-origin',
        })

        # Set cookies if provided
        if cookies:
            self._set_cookies(cookies)
        else:
            print("⚠️  WARNING: No cookies provided. API requests may fail.")
            print("   Set FG_COOKIES environment variable or pass cookies parameter.")

    def _set_cookies(self, cookie_string: str):
        """
        Parse cookie string and add to session.

        Args:
            cookie_string: Cookie string from browser (key1=value1; key2=value2)
        """
        # Parse cookie string into dict
        cookies = {}
        for cookie in cookie_string.split('; '):
            if '=' in cookie:
                key, value = cookie.split('=', 1)
                cookies[key] = value

        # Update session cookies
        self.session.cookies.update(cookies)
        print(f"✓ Loaded {len(cookies)} cookies")

    def get_team_roster(self, team_id: int) -> dict:
        """
        Fetch roster and depth chart data for a single team.

        Args:
            team_id: FanGraphs team ID (1-30)

        Returns:
            Dict with roster data (list of players)
        """
        url = f"{self.BASE_URL}/roster"

        # Use current timestamp as loaddate (mimics FanGraphs behavior)
        loaddate = int(time.time())

        params = {
            'teamid': team_id,
            'loaddate': loaddate
        }

        try:
            response = self.get(url, params)
            data = response.json()

            print(f"  ✓ Fetched {len(data)} players")
            return data

        except Exception as e:
            print(f"  ✗ Error fetching roster for team {team_id}: {e}")
            return []

    def fetch_all_depth_charts(self) -> dict:
        """
        Fetch depth chart data for all 30 MLB teams.

        Returns:
            Dict mapping team_id to roster data
        """
        print("\nFetching FanGraphs depth charts for all 30 teams...")
        print("=" * 80)

        all_rosters = {}
        total_players = 0

        # FanGraphs team IDs are 1-30
        for team_id in range(1, 31):
            print(f"\n[Team {team_id}/30] Fetching roster...")

            roster_data = self.get_team_roster(team_id)

            if roster_data:
                all_rosters[team_id] = roster_data
                total_players += len(roster_data)

        print("\n" + "=" * 80)
        print(f"✓ Successfully fetched {len(all_rosters)} team rosters")
        print(f"✓ Total players: {total_players}")

        return all_rosters


def extract_cookies_from_curl(curl_command: str) -> str:
    """
    Extract cookies from a curl command.

    Args:
        curl_command: Full curl command from browser DevTools

    Returns:
        Cookie string
    """
    import re

    # Find cookie header in curl command
    # Look for -H 'cookie: ...' or -H "cookie: ..."
    cookie_match = re.search(r"-H\s+['\"]cookie:\s*([^'\"]+)['\"]", curl_command, re.IGNORECASE)

    if cookie_match:
        return cookie_match.group(1)

    # Also try -b flag (curl's cookie flag)
    cookie_match = re.search(r"-b\s+['\"]([^'\"]+)['\"]", curl_command)
    if cookie_match:
        return cookie_match.group(1)

    return None


def get_cookies_from_env() -> str:
    """
    Get FanGraphs cookies from environment variable.

    Returns:
        Cookie string or None
    """
    cookies = os.environ.get('FG_COOKIES')

    if not cookies:
        print("\n⚠️  FG_COOKIES environment variable not set!")
        print("\nTo provide cookies, you have 3 options:")
        print("\n1. Paste a curl command (easiest):")
        print("   python fetch_fg_depth_charts.py --curl 'curl https://...'")
        print("\n2. Set environment variable:")
        print("   export FG_COOKIES='your-cookie-string-here'")
        print("\n3. Pass cookies directly:")
        print("   python fetch_fg_depth_charts.py --cookies 'your-cookie-string'")
        print("\nTo get a curl command:")
        print("1. Log in to FanGraphs.com")
        print("2. Open Developer Tools (F12) → Network tab")
        print("3. Visit: https://www.fangraphs.com/api/depth-charts/roster?teamid=1")
        print("4. Right-click the request → Copy → Copy as cURL")
        print("5. Paste it with --curl flag")

    return cookies


def main():
    """Main execution function."""

    import argparse

    parser = argparse.ArgumentParser(
        description='Fetch FanGraphs depth chart data for all MLB teams'
    )
    parser.add_argument(
        '--curl',
        type=str,
        help='Full curl command from browser (easiest option)'
    )
    parser.add_argument(
        '--cookies',
        type=str,
        help='FanGraphs cookie string (or set FG_COOKIES env var)'
    )
    parser.add_argument(
        '--delay',
        type=float,
        default=2.0,
        help='Delay between requests in seconds (default: 2.0)'
    )
    parser.add_argument(
        '--output-dir',
        type=Path,
        help='Output directory for JSON files (default: data/raw/fg_rosters/)'
    )

    args = parser.parse_args()

    # Get cookies from curl command, args, or environment
    cookies = None

    if args.curl:
        print("📋 Extracting cookies from curl command...")
        cookies = extract_cookies_from_curl(args.curl)
        if cookies:
            print(f"✓ Successfully extracted cookies from curl command")
        else:
            print("✗ Could not find cookies in curl command")
            print("   Make sure you copied the full curl command including headers")

    if not cookies:
        cookies = args.cookies or get_cookies_from_env()

    if not cookies:
        print("\n✗ No cookies provided. Cannot proceed.")
        print("  Use --curl, --cookies argument, or set FG_COOKIES environment variable.")
        sys.exit(1)

    # Initialize API client
    api = FanGraphsDepthChartAPI(cookies=cookies, delay=args.delay)

    # Fetch all depth charts
    all_rosters = api.fetch_all_depth_charts()

    if not all_rosters:
        print("\n✗ No roster data fetched")
        sys.exit(1)

    # Determine output directory
    if args.output_dir:
        output_dir = args.output_dir
    else:
        output_dir = Path(__file__).parent.parent.parent / 'data' / 'raw' / 'fg_rosters'

    output_dir.mkdir(parents=True, exist_ok=True)

    # Save individual team files
    print(f"\nSaving roster data to {output_dir}/")

    for team_id, roster_data in all_rosters.items():
        output_file = output_dir / f"team_{team_id:02d}_roster.json"

        with open(output_file, 'w') as f:
            json.dump(roster_data, f, indent=2)

        print(f"  ✓ Saved team {team_id:02d}: {len(roster_data)} players → {output_file.name}")

    # Save combined file
    combined_file = output_dir / "all_rosters_combined.json"

    with open(combined_file, 'w') as f:
        json.dump(all_rosters, f, indent=2)

    print(f"\n✓ Saved combined file: {combined_file}")
    print(f"✓ Total teams: {len(all_rosters)}")
    print(f"✓ Total players: {sum(len(r) for r in all_rosters.values())}")
    print(f"\n✓ Ready to load into SQLite with load_fg_rosters.py")


if __name__ == "__main__":
    main()
