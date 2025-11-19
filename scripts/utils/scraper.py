"""
Generic web scraping utilities for MLB data collection.
"""

import time
import requests
from bs4 import BeautifulSoup
from typing import Optional, Dict
import json
from pathlib import Path


class WebScraper:
    """Base class for web scraping with rate limiting and error handling."""

    def __init__(self, delay: float = 2.0):
        """
        Initialize scraper.

        Args:
            delay: Seconds to wait between requests (default 2.0)
        """
        self.delay = delay
        self.last_request_time = 0
        self.session = requests.Session()
        self.session.headers.update({
            'User-Agent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36'
        })

    def get(self, url: str, params: Optional[Dict] = None) -> requests.Response:
        """
        Make GET request with rate limiting.

        Args:
            url: URL to fetch
            params: Optional query parameters

        Returns:
            Response object
        """
        # Rate limiting
        elapsed = time.time() - self.last_request_time
        if elapsed < self.delay:
            time.sleep(self.delay - elapsed)

        try:
            response = self.session.get(url, params=params, timeout=30)
            response.raise_for_status()
            self.last_request_time = time.time()
            return response
        except requests.RequestException as e:
            print(f"Error fetching {url}: {e}")
            raise

    def get_soup(self, url: str, params: Optional[Dict] = None) -> BeautifulSoup:
        """
        Fetch URL and return BeautifulSoup object.

        Args:
            url: URL to fetch
            params: Optional query parameters

        Returns:
            BeautifulSoup parsed HTML
        """
        response = self.get(url, params)
        return BeautifulSoup(response.text, 'html.parser')

    def save_cache(self, data: dict, filepath: Path):
        """Save data to JSON cache file."""
        filepath.parent.mkdir(parents=True, exist_ok=True)
        with open(filepath, 'w') as f:
            json.dump(data, f, indent=2)
        print(f"Saved cache to {filepath}")

    def load_cache(self, filepath: Path) -> Optional[dict]:
        """Load data from JSON cache file if it exists."""
        if filepath.exists():
            with open(filepath, 'r') as f:
                print(f"Loaded cache from {filepath}")
                return json.load(f)
        return None


# MLB team code mappings
TEAM_CODES = {
    'ARI': 'Diamondbacks', 'ATL': 'Braves', 'BAL': 'Orioles', 'BOS': 'Red Sox',
    'CHC': 'Cubs', 'CHW': 'White Sox', 'CIN': 'Reds', 'CLE': 'Guardians',
    'COL': 'Rockies', 'DET': 'Tigers', 'HOU': 'Astros', 'KC': 'Royals',
    'LAA': 'Angels', 'LAD': 'Dodgers', 'MIA': 'Marlins', 'MIL': 'Brewers',
    'MIN': 'Twins', 'NYM': 'Mets', 'NYY': 'Yankees', 'OAK': 'Athletics',
    'PHI': 'Phillies', 'PIT': 'Pirates', 'SD': 'Padres', 'SEA': 'Mariners',
    'SF': 'Giants', 'STL': 'Cardinals', 'TB': 'Rays', 'TEX': 'Rangers',
    'TOR': 'Blue Jays', 'WSH': 'Nationals'
}

TEAM_CODES_REVERSE = {v: k for k, v in TEAM_CODES.items()}

# FanGraphs team URL mappings (lowercase, no spaces)
FANGRAPHS_TEAM_URLS = {
    'ARI': 'diamondbacks', 'ATL': 'braves', 'BAL': 'orioles', 'BOS': 'redsox',
    'CHC': 'cubs', 'CHW': 'whitesox', 'CIN': 'reds', 'CLE': 'guardians',
    'COL': 'rockies', 'DET': 'tigers', 'HOU': 'astros', 'KC': 'royals',
    'LAA': 'angels', 'LAD': 'dodgers', 'MIA': 'marlins', 'MIL': 'brewers',
    'MIN': 'twins', 'NYM': 'mets', 'NYY': 'yankees', 'OAK': 'athletics',
    'PHI': 'phillies', 'PIT': 'pirates', 'SD': 'padres', 'SEA': 'mariners',
    'SF': 'giants', 'STL': 'cardinals', 'TB': 'rays', 'TEX': 'rangers',
    'TOR': 'bluejays', 'WSH': 'nationals'
}


def save_to_csv(data: list, filepath: Path, fieldnames: list):
    """
    Save list of dicts to CSV file.

    Args:
        data: List of dictionaries
        filepath: Output file path
        fieldnames: Column names
    """
    import csv

    filepath.parent.mkdir(parents=True, exist_ok=True)

    with open(filepath, 'w', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(data)

    print(f"Saved {len(data)} rows to {filepath}")


def load_from_csv(filepath: Path) -> list:
    """Load CSV file into list of dicts."""
    import csv

    with open(filepath, 'r') as f:
        return list(csv.DictReader(f))
