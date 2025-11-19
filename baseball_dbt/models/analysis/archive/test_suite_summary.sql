-- Test suite summary - runs all tests and reports results
-- Use this as the main entry point to validate the positional flexibility system
{{ config(materialized='view') }}

WITH defensive_tests AS (
    SELECT 'Defensive Competency' as test_suite, *
    FROM {{ ref('test_defensive_competency') }}
),

flexibility_tests AS (
    SELECT 'Position Flexibility' as test_suite, *
    FROM {{ ref('test_position_flexibility') }}
),

dollar_tests AS (
    SELECT 'Dollar Values' as test_suite, *
    FROM {{ ref('test_flexibility_dollars') }}
),

integration_tests AS (
    SELECT 'Integration' as test_suite, *
    FROM {{ ref('test_integration_end_to_end') }}
),

all_tests AS (
    SELECT * FROM defensive_tests
    UNION ALL
    SELECT * FROM flexibility_tests
    UNION ALL
    SELECT * FROM dollar_tests
    UNION ALL
    SELECT * FROM integration_tests
),

summary_by_suite AS (
    SELECT
        test_suite,
        COUNT(*) as total_tests,
        SUM(CASE WHEN status = 'PASS' THEN 1 ELSE 0 END) as passed,
        SUM(CASE WHEN status = 'FAIL' THEN 1 ELSE 0 END) as failed,
        ROUND(100.0 * SUM(CASE WHEN status = 'PASS' THEN 1 ELSE 0 END) / COUNT(*), 1) as pass_rate
    FROM all_tests
    GROUP BY test_suite
)

SELECT
    '=== TEST SUITE SUMMARY ===' as section,
    NULL as test_suite,
    NULL as test_name,
    NULL as status,
    NULL as details

UNION ALL

SELECT
    'Summary' as section,
    test_suite,
    total_tests || ' tests' as test_name,
    passed || ' passed, ' || failed || ' failed' as status,
    pass_rate || '% pass rate' as details
FROM summary_by_suite

UNION ALL

SELECT
    '=== DETAILED RESULTS ===' as section,
    NULL, NULL, NULL, NULL

UNION ALL

SELECT
    'Details' as section,
    test_suite,
    test_name,
    status,
    COALESCE(extra_info, 'Failures: ' || CAST(failures AS TEXT)) as details
FROM all_tests

ORDER BY section DESC, test_suite, test_name
