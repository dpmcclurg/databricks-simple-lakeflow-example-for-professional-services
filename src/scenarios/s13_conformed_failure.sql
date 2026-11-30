-- S13. The conformed dimensions fail; the engagement domain carries on.
-- A client row with a null key makes dim_client fail its update
-- (FAIL UPDATE). An engagement changes at the same time.
-- Expect: in gold_engagement_job, gold_conformed fails, gold_engagement
-- still runs (run_if: AT_LEAST_ONE_SUCCESS) on the last good dim_client, and
-- the error alert has something to report. Afterwards run s13_fix.
-- Then run: gold_engagement_job (expect the run to end failed, with gold_engagement succeeded)
-- @change
INSERT INTO ${catalog}.${silver_schema}.client
SELECT CAST(NULL AS INT), 'Client with no key', 'Retail', 'Europe', false, current_timestamp()
WHERE NOT EXISTS (SELECT 1 FROM ${catalog}.${silver_schema}.client WHERE client_id IS NULL);

UPDATE ${catalog}.${silver_schema}.engagement
SET status = 'On hold', updated_at = current_timestamp()
WHERE engagement_id = 1005;
-- @check
SELECT CASE
         WHEN (SELECT status FROM ${catalog}.${gold_schema}.dim_engagement WHERE engagement_id = 1005 AND is_current) = 'On hold'
          AND (SELECT count(*) FROM ${catalog}.${gold_schema}.dim_client WHERE client_id IS NULL) = 0
           THEN 'PASS: engagement change loaded; dim_client kept its last good version'
         ELSE raise_error('FAIL: see the gold_engagement_job run graph')
       END AS result;

SELECT pipeline_name, timestamp, message, error_detail
FROM ${catalog}.${ops_schema}.v_errors
ORDER BY timestamp DESC
LIMIT 5;
