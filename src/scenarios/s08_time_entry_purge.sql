-- S8. A time entry is purged from silver.
-- Expect: it stays in fact_time_entry, which keeps entries as posted.
-- Then run: gold_time_job
-- @change
DELETE FROM ${catalog}.${silver_schema}.time_entry WHERE time_entry_id = 42;
-- @check
SELECT CASE
         WHEN (SELECT count(*) FROM ${catalog}.${silver_schema}.time_entry WHERE time_entry_id = 42) = 0
          AND (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_time_entry WHERE time_entry_id = 42) = 1
           THEN 'PASS: gone from silver, kept in gold'
         ELSE raise_error('FAIL: entry 42 should be absent from silver and present once in gold')
       END AS result;
