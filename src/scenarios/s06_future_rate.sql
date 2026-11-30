-- S6. A new rate is added for next year (timekeeper 5, STANDARD, 2027-01-01).
-- Expect: the 2026 rate period now ends 2026-12-31 and the new rate starts
-- the next day in the rate-by-day table.
-- Then run: gold_time_job
-- @change
MERGE INTO ${catalog}.${silver_schema}.timekeeper_rate t
USING (SELECT 5 AS timekeeper_id, 'STANDARD' AS rate_type, DATE'2027-01-01' AS effective_date,
              CAST(999.00 AS DECIMAL(12,2)) AS rate_amount, current_timestamp() AS updated_at) s
ON t.timekeeper_id = s.timekeeper_id AND t.rate_type = s.rate_type AND t.effective_date = s.effective_date
WHEN NOT MATCHED THEN INSERT *;
-- @check
SELECT CASE
         WHEN (SELECT valid_to FROM ${catalog}.${gold_schema}.dim_timekeeper_rate
               WHERE timekeeper_id = 5 AND rate_type = 'STANDARD' AND valid_from = DATE'2026-01-01') = DATE'2026-12-31'
          AND max(CASE WHEN calendar_date = DATE'2027-01-01' THEN rate_amount END) = 999.00
          AND max(CASE WHEN calendar_date = DATE'2026-12-31' THEN rate_amount END) <> 999.00
           THEN 'PASS: 2026 period closes 2026-12-31; 999.00 from 2027-01-01'
         ELSE raise_error('FAIL: the rate boundary is wrong')
       END AS result
FROM ${catalog}.${gold_schema}.fact_timekeeper_rate_detail
WHERE timekeeper_id = 5 AND rate_type = 'STANDARD'
  AND calendar_date IN (DATE'2026-12-31', DATE'2027-01-01');
