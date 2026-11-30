-- S7. A budget is restated (engagement 1003, 2025-01-01 quarter).
-- Expect: fact_engagement_budget follows silver.
-- Then run: gold_engagement_job. Record the technique for fact_engagement_budget.
-- @change
UPDATE ${catalog}.${silver_schema}.engagement_budget
SET budget_amount = budget_amount + 1000, updated_at = current_timestamp()
WHERE engagement_id = 1003 AND budget_period = DATE'2025-01-01';
-- @check
SELECT CASE
         WHEN g.budget_amount = s.budget_amount THEN concat('PASS: gold budget ', g.budget_amount, ' matches silver')
         ELSE raise_error(concat('FAIL: gold ', g.budget_amount, ', silver ', s.budget_amount))
       END AS result
FROM ${catalog}.${gold_schema}.fact_engagement_budget g
JOIN ${catalog}.${silver_schema}.engagement_budget s
  ON s.engagement_id = g.engagement_id AND s.budget_period = g.budget_period
WHERE g.engagement_id = 1003 AND g.budget_period = DATE'2025-01-01';
