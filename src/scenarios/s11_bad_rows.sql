-- S11. Bad rows: one time entry with negative hours, one with a rate type
-- that has no rate.
-- Expect: the negative row is dropped (and counted); the other loads and is
-- counted by the rate_found warning.
-- Then run: gold_time_job
-- @change
MERGE INTO ${catalog}.${silver_schema}.time_entry t
USING (
  SELECT CAST(900001 AS BIGINT) AS time_entry_id, 5 AS timekeeper_id, 1001 AS engagement_id, DATE'2026-10-15' AS work_date,
         CAST(-2.00 AS DECIMAL(6,2)) AS hours, 'STANDARD' AS rate_type, 'Negative hours test' AS narrative, current_timestamp() AS posted_at
  UNION ALL
  SELECT CAST(900002 AS BIGINT), 5, 1001, DATE'2026-10-15', CAST(1.00 AS DECIMAL(6,2)), 'UNKNOWN', 'Missing rate test', current_timestamp()
) s
ON t.time_entry_id = s.time_entry_id
WHEN NOT MATCHED THEN INSERT *;
-- @check
SELECT CASE
         WHEN (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_time_entry WHERE time_entry_id = 900001) = 0
          AND (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_time_entry_valued WHERE time_entry_id = 900002 AND rate_amount IS NULL) = 1
           THEN 'PASS: negative row dropped; missing-rate row loaded with a null rate'
         ELSE raise_error('FAIL: expectations did not act as expected')
       END AS result;

SELECT dataset, expectation, passed_records, failed_records, timestamp
FROM ${catalog}.${ops_schema}.v_expectations
WHERE expectation IN ('hours_not_negative', 'rate_found') AND failed_records > 0
ORDER BY timestamp DESC
LIMIT 10;
