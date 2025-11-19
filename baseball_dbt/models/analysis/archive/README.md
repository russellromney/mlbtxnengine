# Archived Test Views

These custom test SQL views were replaced by dbt's native testing framework.

## Migration

The following custom views:
- `test_defensive_competency.sql`
- `test_position_flexibility.sql`
- `test_flexibility_dollars.sql`
- `test_integration_end_to_end.sql`
- `test_suite_summary.sql`

Have been replaced with:
1. **Schema tests** in `models/core/schema.yml`
2. **Data tests** in `tests/` directory

## New Testing Approach

Use `dbt test` instead of querying these views.

See `TESTING.md` for complete documentation.
