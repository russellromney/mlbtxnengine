# MLB Offseason Transaction Builder

A system for designing and evaluating realistic MLB offseason transaction scenarios.

## Project Structure

- `data/` - Data storage
  - `raw/` - Original downloaded data
  - `processed/` - Cleaned and merged data
  - `reference/` - Lookup tables and constants
- `scripts/` - Data fetching and processing scripts
  - `fetch/` - Web scraping and data collection
  - `process/` - Data cleaning and transformation
  - `utils/` - Shared utilities
- `scenarios/` - Transaction scenario definitions

## Setup

```bash
uv sync
```

## Usage

See `DATA_ACQUISITION_PLAN.md` and `FRAMEWORK.md` for detailed documentation.
