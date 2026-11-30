-- S9. The pitfalls. No change to silver.
-- Run the gold_pitfalls pipeline twice (it's in no job), then step=check.
-- Expect: the pitfall tables report a full recompute, with the reason in
-- planning_details. Compare with the gold tables in S1.
-- @change
SELECT 'Nothing to change. Run the gold_pitfalls pipeline twice, then step=check.' AS next_step;
-- @check
SELECT flow_name, technique, message, planning_details
FROM ${catalog}.${ops_schema}.v_refresh_technique_latest
WHERE pipeline_name LIKE '%gold_pitfalls%'
ORDER BY flow_name;
