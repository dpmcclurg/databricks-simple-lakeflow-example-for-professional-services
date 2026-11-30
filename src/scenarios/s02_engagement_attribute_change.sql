-- S2. An engagement changes in silver (which keeps no history).
-- Expect: the old version closes and a new one opens in
-- dim_engagement_history; dim_engagement shows both.
-- Then run: gold_engagement_job
-- @change
UPDATE ${catalog}.${silver_schema}.engagement
SET status = 'On hold', updated_at = current_timestamp()
WHERE engagement_id = 1001;
-- @check
SELECT CASE
         WHEN count(*) >= 2 AND count_if(__END_AT IS NULL) = 1 AND count_if(__END_AT IS NULL AND status = 'On hold') = 1
           THEN concat('PASS: ', count(*), ' versions, current status On hold')
         ELSE raise_error(concat('FAIL: ', count(*), ' versions, ', count_if(__END_AT IS NULL), ' open'))
       END AS result
FROM ${catalog}.${gold_schema}.dim_engagement_history
WHERE engagement_id = 1001;

SELECT engagement_id, status, valid_from, valid_to, is_current
FROM ${catalog}.${gold_schema}.dim_engagement
WHERE engagement_id = 1001
ORDER BY valid_from;
