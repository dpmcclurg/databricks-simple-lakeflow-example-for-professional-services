-- S15. Adding a table. Copy this file into src/gold_time/, then
--   databricks bundle deploy --var catalog=<catalog>
--   databricks bundle run gold_time_job --var catalog=<catalog>
-- The pipeline reads the dependency from the FROM clause and puts the new
-- table after fact_time_entry_valued. There's no dependency list to edit.
CREATE OR REFRESH MATERIALIZED VIEW fact_hours_by_month
COMMENT 'Hours and value per engagement per month.'
AS
SELECT engagement_id,
       trunc(work_date, 'MM') AS work_month,
       SUM(hours)             AS hours,
       SUM(value_amount)      AS value_amount,
       COUNT(*)               AS time_entries
FROM fact_time_entry_valued
GROUP BY engagement_id, trunc(work_date, 'MM');
