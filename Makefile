.PHONY: help clean clean-db clean-dbt deps \
        load-fielding load-projections load-prospects load-historical load-contracts load-all \
        build test docs validate shell \
        rebuild all init quick

# Variables
PYTHON := uv run python
DBT := uv run dbt
DB_PATH := baseball.db
SCRIPTS_DIR := baseball_dbt/scripts

# Default target
help:
	@echo "Baseball Data Pipeline - Make Commands"
	@echo ""
	@echo "Clean:"
	@echo "  make clean-db          Delete baseball.db (nuclear option)"
	@echo "  make clean-dbt         Delete dbt artifacts (target/, logs/, dbt_packages/)"
	@echo "  make clean             Both clean-db + clean-dbt"
	@echo ""
	@echo "Data Loading:"
	@echo "  make load-fielding     Load fielding data (2010-2025)"
	@echo "  make load-projections  Load Steamer projections (2024-2026)"
	@echo "  make load-prospects    Load FanGraphs prospect boards (2017-2025)"
	@echo "  make load-historical   Load historical batting/pitching stats (2017-2025)"
	@echo "  make load-contracts    Create empty contracts table (no data source yet)"
	@echo "  make load-all          Load ALL data sources"
	@echo ""
	@echo "dbt:"
	@echo "  make deps              Install dbt packages (dbt-utils)"
	@echo "  make build             dbt build (runs models + tests in DAG order)"
	@echo "  make test              dbt test (run tests only)"
	@echo "  make docs              Generate and serve dbt docs"
	@echo ""
	@echo "Composite:"
	@echo "  make rebuild           Full rebuild: clean + load-all + deps + build"
	@echo "  make all               Alias for rebuild"
	@echo "  make init              First-time setup: deps + load-all + build"
	@echo "  make quick             Rebuild just core flexibility models (fast dev)"
	@echo ""
	@echo "Utility:"
	@echo "  make validate          Show top 25 multi-position players"
	@echo "  make shell             Open SQLite interactive shell"
	@echo ""

# ============================================================================
# Clean Commands
# ============================================================================

clean-db:
	@echo "🗑️  Deleting database..."
	rm -f $(DB_PATH)
	@echo "✅ Database deleted"

clean-dbt:
	@echo "🗑️  Cleaning dbt artifacts..."
	cd baseball_dbt && rm -rf target/ logs/ dbt_packages/
	@echo "✅ dbt artifacts cleaned"

clean: clean-db clean-dbt

# ============================================================================
# Data Loading Commands
# ============================================================================

load-fielding:
	@echo "📊 Loading fielding data..."
	$(PYTHON) $(SCRIPTS_DIR)/load_fielding_data.py
	@echo "✅ Fielding data loaded"

load-projections:
	@echo "📊 Loading projection data..."
	$(PYTHON) $(SCRIPTS_DIR)/load_projections.py
	@echo "✅ Projection data loaded"

load-prospects:
	@echo "📊 Loading prospect rankings..."
	$(PYTHON) $(SCRIPTS_DIR)/load_prospects.py
	@echo "✅ Prospect data loaded"

load-historical:
	@echo "📊 Loading historical stats..."
	$(PYTHON) $(SCRIPTS_DIR)/load_historical_stats.py
	@echo "✅ Historical stats loaded"

load-contracts:
	@echo "📊 Loading contracts data..."
	$(PYTHON) $(SCRIPTS_DIR)/load_contracts.py
	@echo "✅ Contracts data loaded"

load-rosters:
	@echo "📊 Loading FanGraphs rosters..."
	$(PYTHON) $(SCRIPTS_DIR)/load_fg_rosters.py
	@echo "✅ FG rosters data loaded"

load-all: load-fielding load-projections load-prospects load-historical load-contracts load-rosters
	@echo "✅ All data loaded"

# ============================================================================
# dbt Commands
# ============================================================================

deps:
	@echo "📦 Installing dbt dependencies..."
	cd baseball_dbt && $(DBT) deps
	@echo "✅ dbt dependencies installed"

build:
	@echo "🏗️  Building dbt models and running tests..."
	cd baseball_dbt && $(DBT) build
	@echo "✅ dbt build complete"

test:
	@echo "🧪 Running dbt build (models + tests)..."
	cd baseball_dbt && $(DBT) build
	@echo "✅ Tests complete"

docs:
	@echo "📚 Generating dbt documentation..."
	cd baseball_dbt && $(DBT) docs generate && $(DBT) docs serve

# ============================================================================
# Composite Commands
# ============================================================================

rebuild: clean load-all deps build
	@echo "✅ Full rebuild complete!"

all: rebuild

init: deps load-all build
	@echo "✅ Initial setup complete!"

quick:
	@echo "⚡ Quick rebuild of flexibility models..."
	cd baseball_dbt && $(DBT) run --select core_positional_flexibility_v4+ && $(DBT) test --select core_positional_flexibility_v4+
	@echo "✅ Quick rebuild complete"

# ============================================================================
# Utility Commands
# ============================================================================

validate:
	@echo "📊 Top 25 Multi-Position Players:"
	@sqlite3 $(DB_PATH) "SELECT player_name, primary_position, total_positions, positions_played, ROUND(position_flex_bonus_dollars/1000000.0, 2) as bonus_M FROM core_positional_flexibility_dollars ORDER BY position_flex_bonus_dollars DESC LIMIT 25" -header -column

shell:
	@echo "🐚 Opening SQLite shell (Ctrl+D to exit)..."
	@sqlite3 $(DB_PATH)
