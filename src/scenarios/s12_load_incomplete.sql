-- S12. A load is still running when silver changes.
-- Expect: gold_engagement_job's load_complete task fails and neither
-- pipeline runs. Afterwards run s12_fix (step=change).
-- Then run: gold_engagement_job (expect it to fail at load_complete)
-- @change
MERGE INTO ${catalog}.${silver_schema}.load_control t
USING (SELECT 'engagement' AS source_table, CAST(2 AS BIGINT) AS load_id, 'RUNNING' AS status,
              current_timestamp() AS started_at, CAST(NULL AS TIMESTAMP) AS completed_at) s
ON t.source_table = s.source_table AND t.load_id = s.load_id
WHEN MATCHED THEN UPDATE SET status = 'RUNNING', completed_at = NULL
WHEN NOT MATCHED THEN INSERT *;

UPDATE ${catalog}.${silver_schema}.engagement
SET status = 'On hold', updated_at = current_timestamp()
WHERE engagement_id = 1004;
-- @check
SELECT source_table, load_id, status, started_at, completed_at
FROM ${catalog}.${silver_schema}.load_control
WHERE source_table = 'engagement'
ORDER BY load_id;
