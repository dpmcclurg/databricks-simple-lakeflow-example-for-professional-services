-- PITFALL: SUM over DOUBLE.
--
-- Floating-point addition depends on order, so a sum can't be patched with
-- just the changed rows. Keep money and hours DECIMAL (fact_engagement_budget
-- and fact_time_entry_valued do).
CREATE OR REFRESH MATERIALIZED VIEW pitfall_double_sum
COMMENT 'PITFALL: SUM over DOUBLE. Cannot refresh incrementally.'
AS
SELECT engagement_id,
       SUM(CAST(hours AS DOUBLE)) AS total_hours
FROM ${catalog}.${silver_schema}.time_entry
GROUP BY engagement_id;
