-- S14. The table update trigger starts the job by itself.
-- First redeploy with triggers on:
--   databricks bundle deploy --var catalog=<catalog> --var trigger_pause_status=UNPAUSED
-- Then run this change and watch gold_time_job start about a minute later
-- (wait_after_last_change_seconds: 60).
-- @change
UPDATE ${catalog}.${silver_schema}.timekeeper_rate
SET rate_amount = rate_amount + 10, updated_at = current_timestamp()
WHERE timekeeper_id = 6 AND rate_type = 'STANDARD' AND effective_date = DATE'2026-01-01';

SELECT current_timestamp() AS changed_at;
-- @check
SELECT max(timestamp) AS last_gold_time_update
FROM ${catalog}.${ops_schema}.event_log_gold_time
WHERE event_type = 'update_progress';
