-- S0. Row counts right after the setup job, before any change test.
-- Run with step=check.
-- @change
SELECT 'Nothing to change. Run with step=check.' AS next_step;
-- @check
WITH counts AS (
  SELECT 'silver.client' AS table_name, 50 AS expected, (SELECT count(*) FROM ${catalog}.${silver_schema}.client) AS actual
  UNION ALL SELECT 'silver.engagement', 300, (SELECT count(*) FROM ${catalog}.${silver_schema}.engagement)
  UNION ALL SELECT 'silver.engagement_budget', 3600, (SELECT count(*) FROM ${catalog}.${silver_schema}.engagement_budget)
  UNION ALL SELECT 'silver.timekeeper', 120, (SELECT count(*) FROM ${catalog}.${silver_schema}.timekeeper)
  UNION ALL SELECT 'silver.timekeeper_rate', 1800, (SELECT count(*) FROM ${catalog}.${silver_schema}.timekeeper_rate)
  UNION ALL SELECT 'silver.time_entry', 200000, (SELECT count(*) FROM ${catalog}.${silver_schema}.time_entry)
  UNION ALL SELECT 'gold.dim_client', 50, (SELECT count(*) FROM ${catalog}.${gold_schema}.dim_client)
  UNION ALL SELECT 'gold.dim_timekeeper', 120, (SELECT count(*) FROM ${catalog}.${gold_schema}.dim_timekeeper)
  UNION ALL SELECT 'gold.dim_date', 4018, (SELECT count(*) FROM ${catalog}.${gold_schema}.dim_date)
  UNION ALL SELECT 'gold.dim_engagement_history', 300, (SELECT count(*) FROM ${catalog}.${gold_schema}.dim_engagement_history)
  UNION ALL SELECT 'gold.dim_engagement', 300, (SELECT count(*) FROM ${catalog}.${gold_schema}.dim_engagement)
  UNION ALL SELECT 'gold.fact_engagement_budget', 3600, (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_engagement_budget)
  UNION ALL SELECT 'gold.dim_timekeeper_rate', 1800, (SELECT count(*) FROM ${catalog}.${gold_schema}.dim_timekeeper_rate)
  UNION ALL SELECT 'gold.fact_timekeeper_rate_detail', 1183320, (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_timekeeper_rate_detail)
  UNION ALL SELECT 'gold.fact_time_entry', 200000, (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_time_entry)
  UNION ALL SELECT 'gold.fact_time_entry_valued', 200000, (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_time_entry_valued)
)
SELECT table_name, expected, actual,
       CASE WHEN expected = actual THEN 'PASS' ELSE raise_error(concat('FAIL: ', table_name, ' has ', actual, ' rows, expected ', expected)) END AS result
FROM counts
ORDER BY table_name;

SELECT CASE
         WHEN count_if(rate_amount IS NULL) = 0 THEN concat('PASS: every one of ', count(*), ' time entries has a rate')
         ELSE raise_error(concat('FAIL: ', count_if(rate_amount IS NULL), ' time entries have no rate'))
       END AS result
FROM ${catalog}.${gold_schema}.fact_time_entry_valued;
