-- S5. A past rate is corrected (timekeeper 5, STANDARD, effective 2025-01-01).
-- Expect: the rate dimension, every day of 2025 in the rate-by-day table, and
-- the value of every 2025 STANDARD time entry for timekeeper 5 change.
-- Then run: gold_time_job. Record the technique of each of the three tables.
-- @change
UPDATE ${catalog}.${silver_schema}.timekeeper_rate
SET rate_amount = rate_amount + 25, updated_at = current_timestamp()
WHERE timekeeper_id = 5 AND rate_type = 'STANDARD' AND effective_date = DATE'2025-01-01';
-- @check
WITH s AS (
  SELECT rate_amount AS silver_rate FROM ${catalog}.${silver_schema}.timekeeper_rate
  WHERE timekeeper_id = 5 AND rate_type = 'STANDARD' AND effective_date = DATE'2025-01-01'
),
dim AS (
  SELECT rate_amount AS dim_rate FROM ${catalog}.${gold_schema}.dim_timekeeper_rate
  WHERE timekeeper_id = 5 AND rate_type = 'STANDARD' AND valid_from = DATE'2025-01-01'
),
days AS (
  SELECT count(*) AS days, count_if(d.rate_amount <> s.silver_rate) AS wrong_days
  FROM ${catalog}.${gold_schema}.fact_timekeeper_rate_detail d CROSS JOIN s
  WHERE d.timekeeper_id = 5 AND d.rate_type = 'STANDARD' AND year(d.calendar_date) = 2025
),
entries AS (
  SELECT count(*) AS entries, count_if(v.rate_amount <> s.silver_rate) AS wrong_entries
  FROM ${catalog}.${gold_schema}.fact_time_entry_valued v CROSS JOIN s
  WHERE v.timekeeper_id = 5 AND v.rate_type = 'STANDARD' AND year(v.work_date) = 2025
)
SELECT CASE
         WHEN dim.dim_rate = s.silver_rate AND days.days = 365 AND days.wrong_days = 0
          AND entries.entries > 0 AND entries.wrong_entries = 0
           THEN concat('PASS: rate ', s.silver_rate, ' in the dimension, all 365 days of 2025, and ', entries.entries, ' valued entries')
         ELSE raise_error(concat('FAIL: dimension ', dim.dim_rate, ' vs silver ', s.silver_rate, '; wrong days ', days.wrong_days,
                                 '; wrong entries ', entries.wrong_entries))
       END AS result
FROM s CROSS JOIN dim CROSS JOIN days CROSS JOIN entries;

SELECT pipeline_name, flow_name, technique
FROM ${catalog}.${ops_schema}.v_refresh_technique_latest
WHERE pipeline_name LIKE '%gold_time%'
ORDER BY flow_name;
