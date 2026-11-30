-- Views over system tables: job runs, cost, and lineage for this bundle's
-- objects. System tables cover every workspace in the account and keep a
-- year of history; they arrive with up to about an hour of delay, so use the
-- event log views for "what just happened" and these for trends.
--
-- Needs SELECT on system.lakeflow, system.billing and system.access.

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_job_runs
COMMENT 'Runs of this bundle''s jobs from system.lakeflow, with how each was triggered and how it ended.'
AS
WITH jobs AS (
  SELECT workspace_id, job_id, name
  FROM system.lakeflow.jobs
  WHERE name LIKE '%gold_engagement_job%' OR name LIKE '%gold_time_job%' OR name LIKE '%gold_on_lakeflow_%'
  QUALIFY row_number() OVER (PARTITION BY workspace_id, job_id ORDER BY change_time DESC) = 1
)
SELECT j.name AS job_name,
       r.run_id,
       min(r.period_start_time) AS started_at,
       max(r.period_end_time)   AS ended_at,
       max_by(r.trigger_type, r.period_end_time) AS trigger_type,
       max_by(r.result_state, r.period_end_time) AS result_state
FROM system.lakeflow.job_run_timeline r
JOIN jobs j ON j.workspace_id = r.workspace_id AND j.job_id = r.job_id
GROUP BY ALL;

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_pipeline_cost
COMMENT 'DBUs and list-price cost per pipeline per day, from system.billing.'
AS
WITH pipelines AS (
  SELECT DISTINCT origin.pipeline_id, origin.pipeline_name
  FROM ${catalog}.${ops_schema}.event_log_all
)
SELECT u.usage_date,
       p.pipeline_name,
       u.sku_name,
       SUM(u.usage_quantity)                          AS dbus,
       SUM(u.usage_quantity * lp.pricing.default)     AS list_cost
FROM system.billing.usage u
JOIN pipelines p ON p.pipeline_id = u.usage_metadata.dlt_pipeline_id
LEFT JOIN system.billing.list_prices lp
  ON lp.sku_name = u.sku_name
 AND lp.cloud = u.cloud
 AND u.usage_start_time >= lp.price_start_time
 AND (lp.price_end_time IS NULL OR u.usage_start_time < lp.price_end_time)
GROUP BY ALL;

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_lineage
COMMENT 'Table-to-table lineage into this bundle''s gold and platinum schemas, from system.access.'
AS
SELECT source_table_full_name,
       target_table_full_name,
       entity_type,
       max(event_time) AS last_seen
FROM system.access.table_lineage
WHERE target_table_catalog = '${catalog}'
  AND target_table_schema IN ('${gold_schema}', '${platinum_schema}')
  AND source_table_full_name IS NOT NULL
GROUP BY ALL;
