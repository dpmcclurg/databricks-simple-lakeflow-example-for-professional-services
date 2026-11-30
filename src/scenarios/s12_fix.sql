-- S12 fix. The load finishes. The next gold_engagement_job run picks up the
-- engagement change.
-- @change
UPDATE ${catalog}.${silver_schema}.load_control
SET status = 'COMPLETE', completed_at = current_timestamp()
WHERE source_table = 'engagement' AND load_id = 2;
-- @check
SELECT CASE
         WHEN status = 'On hold' THEN 'PASS: the held change arrived after the load completed'
         ELSE raise_error('FAIL: engagement 1004 does not show the change yet; run gold_engagement_job')
       END AS result
FROM ${catalog}.${gold_schema}.dim_engagement
WHERE engagement_id = 1004 AND is_current;
