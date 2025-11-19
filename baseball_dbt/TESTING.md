# Testing Framework for Positional Flexibility Calculator

## Overview

This testing framework uses **dbt's native testing capabilities** to validate the positional flexibility calculator implementation. Tests are defined in `schema.yml` files and custom test SQL files in the `tests/` directory.

## Test Structure

### Schema Tests (`models/core/schema.yml`)

Built-in dbt tests on model columns:
- **not_null**: Ensures critical fields are populated
- **unique**: Validates primary keys
- **accepted_values**: Checks categorical values (positions, tiers, etc.)
- **expression_is_true**: Custom assertions (percentiles 0-100, bonus caps, etc.)

### Custom Data Tests (`tests/`)

SQL queries that return **failing rows** (dbt convention: 0 rows = pass):

1. **test_defensive_tier_matches_percentile.sql**
   - Validates Elite (90th+ %ile), Above Avg (75-90), Average (25-75), Below Avg (10-25), Poor (<10)

2. **test_multiplier_matches_tier.sql**
   - Confirms defensive multipliers: Elite=1.0, Above Avg=0.85, Average=0.7, Below Avg=0.4, Poor=0.15

3. **test_flexibility_type_matches_position_count.sql**
   - Ensures Multi-Position (3+), Two-Position (2) classifications are correct

4. **test_catcher_versatility_bonus.sql**
   - Verifies catchers who play multiple positions get 1.5x context multiplier

5. **test_war_bonus_cap.sql**
   - Confirms WAR bonus never exceeds 15% of projected WAR

6. **test_total_war_calculation.sql**
   - Validates total_adjusted_war = projected_war + flexibility_war_bonus

7. **test_flexibility_score_vs_primary.sql**
   - Ensures flexibility score >= primary position value (mathematical consistency)

8. **test_bonus_consistency_across_marts.sql**
   - Verifies position_flex_bonus matches between core and mart models

## Running Tests

### Run All Tests
```bash
dbt test
```

### Run Tests for Specific Model
```bash
dbt test --select core_defensive_competency
dbt test --select core_positional_flexibility_v4
dbt test --select core_positional_flexibility_dollars
```

### Run Specific Test
```bash
dbt test --select test_war_bonus_cap
dbt test --select test_defensive_tier_matches_percentile
```

### Run Tests with Detailed Output
```bash
dbt test --store-failures
```

This stores failing rows in the database for debugging.

## Expected Results

All tests should **PASS** with output like:
```
Completed successfully

Done. PASS=15 WARN=0 ERROR=0 SKIP=0 TOTAL=15
```

## Debugging Failed Tests

If a test fails:

1. **Check the failure count**: `dbt test` shows how many rows failed
2. **Store failures**: Run `dbt test --store-failures` to save failing rows
3. **Query failures**: Failed rows are stored in `<test_name>_failures` table
4. **Example**:
   ```sql
   SELECT * FROM test_war_bonus_cap_failures;
   ```

## Validation Report

For human-readable validation output, query the validation report:
```sql
SELECT * FROM validation_report_flexibility LIMIT 25;
```

Shows detailed breakdown for top multi-position players with:
- WAR metrics (projected, bonus, total)
- Flexibility calculations (premium %, context multiplier)
- Dollar values (bonus, total value)
- Defensive breakdown by position

## Test Coverage

| Category | Tests | Coverage |
|----------|-------|----------|
| **Defensive Metrics** | 5 | OAA/DRS/UZR composite, percentiles, tiers, multipliers |
| **Position Flexibility** | 4 | Position counts, types, context multipliers, premium flags |
| **Dollar Values** | 3 | WAR bonus cap, progressive rates, total calculations |
| **Integration** | 1 | End-to-end consistency across models |
| **Total** | **13** | Full pipeline coverage |

## CI/CD Integration

Add to your CI pipeline:
```yaml
- name: Run dbt tests
  run: dbt test --profiles-dir .
```

## Package Dependencies

Some tests use `dbt-utils`:
```yaml
# packages.yml
packages:
  - package: dbt-labs/dbt_utils
    version: 1.1.1
```

Install with:
```bash
dbt deps
```

## Maintenance

Re-run tests after:
- Loading new fielding data (`raw_fielding_stats`)
- Updating prospect projections
- Modifying flexibility calculation logic
- Changing context multipliers or position values

## Known Limitations

1. **Team Context**: Simplified context multipliers without actual team depth charts
2. **Defensive Metrics**: Pre-2016 data lacks OAA (uses DRS/UZR only)
3. **Sample Size**: Requires 20+ recent games or 100+ career games for eligibility
4. **Progressive $/WAR**: Tier-based rates rather than continuous curve

## Example Test Output

```
21:15:23  Running with dbt=1.7.0
21:15:23  Found 8 models, 15 tests, 0 snapshots, 0 analyses, 0 macros, 0 operations, 0 seed files, 0 sources, 0 exposures, 0 metrics, 0 groups

21:15:24  Concurrency: 4 threads (target='dev')
21:15:24
21:15:24  1 of 15 START test accepted_values_core_defensive_competency_defensive_tier .... [RUN]
21:15:24  1 of 15 PASS accepted_values_core_defensive_competency_defensive_tier ......... [PASS in 0.12s]
21:15:24  2 of 15 START test test_war_bonus_cap ......................................... [RUN]
21:15:24  2 of 15 PASS test_war_bonus_cap ................................................ [PASS in 0.08s]
...
21:15:25
21:15:25  Finished running 15 tests in 0 hours 0 minutes and 1.23 seconds (1.23s).
21:15:25
21:15:25  Completed successfully
21:15:25
21:15:25  Done. PASS=15 WARN=0 ERROR=0 SKIP=0 TOTAL=15
```
