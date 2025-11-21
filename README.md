# MLB Transaction Modeling & Offseason Scenario Design

System for designing and evaluating realistic MLB offseason transaction scenarios using player valuations, trade analysis, and roster construction models.

## Goal

Build realistic offseason scenarios for MLB teams by modeling:
- **Trades**: Multi-team deals with prospect/player exchanges
- **Free Agent Signings**: Contract structures and roster fit
- **Roster Construction**: Team needs, positional depth, organizational strategy
- **Payroll Management**: Luxury tax implications, contract timing

## Valuation Components

- **Positional Flexibility**: Multi-position players valued for roster construction (OAA/DRS/UZR-based)
- **Progressive $/WAR**: Marginal value rates (0-1 WAR: $10.6M, 1-2: $7.2M, 2-3+: $5.7M)
- **Trade Value**: Surplus value calculations (projected WAR vs. contract cost)
- **Prospect Value**: FanGraphs rankings with Bayesian outcome analysis

## Architecture

```
Data Sources (CSVs)
├── Fielding: FanGraphs Advanced (2010-2025) - OAA, DRS, UZR
├── Projections: Steamer (2024-2026) - Batting & pitching
├── Prospects: FanGraphs boards (2017-2025) - Rankings & FV grades
├── Historical: FanGraphs stats (2017-2025) - Batting & pitching
└── Contracts: Empty placeholder (source TBD)
    ↓
Python Loaders (baseball_dbt/scripts/)
    ↓
SQLite Database (baseball.db)
    ↓
dbt Transformations (baseball_dbt/models/)
├── Staging: Clean raw data into unified schemas
├── Core: Business logic (defensive competency, flexibility calculator)
├── Marts: Analytics-ready tables (trade values, team analysis)
└── Analysis: Ad-hoc analysis models
    ↓
60 dbt Tests (schema validation + business rules)
```

## Development

### First-Time Setup
```bash
make init          # Install dbt deps, load all data, build models
```

### Daily Workflow
```bash
make help          # See all available commands

# Data operations
make load-all      # Load all raw data from CSVs
make load-fielding # Load just fielding data

# dbt operations
make build         # Run models + tests (dbt build)
make test          # Run tests only
make docs          # Generate & serve dbt docs

# Full pipeline
make rebuild       # Nuclear: delete DB, reload data, rebuild everything
make quick         # Fast iteration: rebuild just flexibility models
```

### Key Files

- `Makefile` - Pipeline orchestration (data loading + dbt commands)
- `baseball_dbt/dbt_project.yml` - dbt configuration
- `baseball_dbt/models/core/core_positional_flexibility_v4.sql` - Main flexibility calculator
- `baseball_dbt/models/core/core_defensive_competency.sql` - Defensive metric composites
- `baseball_dbt/models/core/schema.yml` - Column tests and documentation
- `baseball_dbt/tests/` - Custom business logic tests

### Adding New Data

1. Place CSV in `data/raw/<category>/`
2. Create loader script in `baseball_dbt/scripts/load_<name>.py`
3. Add table creation logic (DROP IF EXISTS + CREATE TABLE)
4. Add `load-<name>` target to Makefile
5. Update `load-all` dependency in Makefile

### Modifying Models

1. Edit SQL in `baseball_dbt/models/`
2. Run `make quick` for fast iteration (single model)
3. Run `make build` to rebuild everything + tests
4. Add tests to `schema.yml` or `tests/` directory

### Database Access

```bash
make shell         # SQLite interactive shell
make validate      # Show top 25 multi-position players
```

## Data Pipeline

**Data Flow**: CSV → Python loaders → SQLite → dbt staging → dbt core → dbt marts

**Volume**: ~65K rows across 5 raw tables

**Refresh**: Run `make rebuild` to completely refresh from CSVs (takes ~2 minutes)

## Key Models

- `core_defensive_competency` - OAA/DRS/UZR composite with percentile tiers
- `core_positional_flexibility_v4` - Multi-position calculator with context multipliers
- `core_positional_flexibility_dollars` - Convert flex premium to WAR bonus & $$
- `mart_trade_values_enhanced_v2` - Complete player valuations with flex bonuses
- `mart_projection_comparison` - Compare projections across systems/years

## Testing

60 tests covering:
- Data integrity (not_null, unique, accepted_values)
- Business rules (WAR bonus ≤15%, tier/percentile alignment)
- Cross-model consistency (bonuses match across marts)

Run `make test` or check results in `make build` output.

## Notes

- Uses SQLite for simplicity (single-file database)
- Positional flexibility is roster value NOT included in WAR
- Progressive $/WAR reflects marginal value, not average value
- 15% WAR bonus cap prevents over-valuing versatility
- Some models disabled pending data sources (depth charts, enhanced trade values)
