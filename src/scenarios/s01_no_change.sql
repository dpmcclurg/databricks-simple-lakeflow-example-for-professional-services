-- S1. No change. Run both domain jobs twice; the second time, nothing in
-- silver changed, so every materialized view should report NO_OP.
-- @change
SELECT 'Nothing to change. Run gold_engagement_job and gold_time_job twice, then step=check.' AS next_step;
-- @check
SELECT pipeline_name, flow_name, technique, timestamp
FROM ${catalog}.${ops_schema}.v_refresh_technique_latest
WHERE pipeline_name NOT LIKE '%gold_pitfalls%'
ORDER BY pipeline_name, flow_name;
