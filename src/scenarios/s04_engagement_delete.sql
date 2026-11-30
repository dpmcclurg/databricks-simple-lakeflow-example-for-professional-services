-- S4. An engagement is hard-deleted in silver.
-- Expect: its current version closes and no new version opens; its budget
-- rows stay (budgets follow their own source).
-- Then run: gold_engagement_job
-- @change
DELETE FROM ${catalog}.${silver_schema}.engagement WHERE engagement_id = 1002;
-- @check
SELECT CASE
         WHEN count(*) >= 1 AND count_if(__END_AT IS NULL) = 0
          AND (SELECT count(*) FROM ${catalog}.${gold_schema}.fact_engagement_budget WHERE engagement_id = 1002) > 0
           THEN concat('PASS: ', count(*), ' closed versions, no open version; budget rows kept')
         ELSE raise_error(concat('FAIL: ', count_if(__END_AT IS NULL), ' open versions'))
       END AS result
FROM ${catalog}.${gold_schema}.dim_engagement_history
WHERE engagement_id = 1002;
