-- Budgets follow silver: a restated amount replaces the old one on the next
-- refresh. Amounts stay DECIMAL; a SUM over DOUBLE can't be maintained
-- incrementally (floating-point sums depend on order).
CREATE OR REFRESH MATERIALIZED VIEW fact_engagement_budget (
  CONSTRAINT budget_key_not_null EXPECT (engagement_id IS NOT NULL AND budget_period IS NOT NULL) ON VIOLATION FAIL UPDATE,
  CONSTRAINT budget_not_negative EXPECT (budget_amount >= 0)
)
COMMENT 'Budget hours and amount per engagement per quarter. Restatable.'
AS
SELECT engagement_id,
       budget_period,
       CAST(budget_hours AS DECIMAL(12,2))  AS budget_hours,
       CAST(budget_amount AS DECIMAL(18,2)) AS budget_amount
FROM ${catalog}.${silver_schema}.engagement_budget;
