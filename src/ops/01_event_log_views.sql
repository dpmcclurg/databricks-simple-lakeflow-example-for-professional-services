-- Views over the published pipeline event logs.
--
-- Each pipeline publishes its event log to this schema (event_log in
-- resources/pipelines.yml). The log already records what a hand-built audit
-- table would: every update and its state, rows written per table, which
-- refresh technique each materialized view used and why, expectation
-- results, and errors. These views just make it easy to read.
--
-- details is a JSON string; details:path.to.field reads one field from it.
-- By default only the pipeline owner can read an event log; grant SELECT on
-- these views to share them.

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.event_log_all
COMMENT 'Every event from every pipeline in this bundle.'
AS
SELECT * FROM ${catalog}.${ops_schema}.event_log_gold_conformed
UNION ALL SELECT * FROM ${catalog}.${ops_schema}.event_log_gold_engagement
UNION ALL SELECT * FROM ${catalog}.${ops_schema}.event_log_gold_time
UNION ALL SELECT * FROM ${catalog}.${ops_schema}.event_log_gold_pitfalls;

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_pipeline_updates
COMMENT 'One row per pipeline update: when it ran and how it ended.'
AS
SELECT origin.pipeline_name,
       origin.pipeline_id,
       origin.update_id,
       min(timestamp) AS started_at,
       max(timestamp) AS ended_at,
       max_by(details:update_progress.state::string, timestamp) FILTER (WHERE event_type = 'update_progress') AS state,
       count_if(level = 'ERROR') AS error_events
FROM ${catalog}.${ops_schema}.event_log_all
WHERE origin.update_id IS NOT NULL
GROUP BY ALL;

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_flow_rows
COMMENT 'Rows written per table per update.'
AS
SELECT origin.pipeline_name,
       origin.update_id,
       origin.flow_name,
       timestamp,
       details:flow_progress.metrics.num_output_rows::bigint     AS output_rows,
       details:flow_progress.metrics.num_upserted_rows::bigint   AS upserted_rows,
       details:flow_progress.metrics.num_deleted_rows::bigint    AS deleted_rows,
       details:flow_progress.data_quality.dropped_records::bigint AS dropped_rows
FROM ${catalog}.${ops_schema}.event_log_all
WHERE event_type = 'flow_progress'
  AND details:flow_progress.status::string = 'COMPLETED';

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_refresh_technique
COMMENT 'How each materialized view refresh was done (ROW_BASED, NO_OP, COMPLETE_RECOMPUTE, ...) and why other techniques were not used.'
AS
WITH planned AS (
  SELECT origin.pipeline_name,
         origin.update_id,
         origin.flow_name,
         timestamp,
         message,
         details:planning_information AS planning_details,
         from_json(details:planning_information,
                   'struct<technique_information: array<struct<maintenance_type: string, is_chosen: boolean, is_applicable: boolean,
                    incrementalization_issues: array<struct<issue_type: string, prevent_incrementalization: boolean,
                    cost_model_rejection_subtype: string>>>>>') AS planning
  FROM ${catalog}.${ops_schema}.event_log_all
  WHERE event_type = 'planning_information'
)
SELECT pipeline_name,
       update_id,
       flow_name,
       timestamp,
       replace(try_element_at(filter(planning.technique_information, t -> t.is_chosen), 1).maintenance_type,
               'MAINTENANCE_TYPE_', '') AS technique,
       to_json(flatten(transform(filter(planning.technique_information, t -> NOT t.is_chosen),
                                 t -> coalesce(t.incrementalization_issues, array())))) AS issues_with_other_techniques,
       message,
       planning_details
FROM planned;

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_refresh_technique_latest
COMMENT 'The most recent refresh technique per materialized view.'
AS
SELECT *
FROM ${catalog}.${ops_schema}.v_refresh_technique
QUALIFY row_number() OVER (PARTITION BY pipeline_name, flow_name ORDER BY timestamp DESC) = 1;

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_expectations
COMMENT 'Expectation results per table per update: rows that passed and failed each rule.'
AS
SELECT origin.pipeline_name,
       origin.update_id,
       timestamp,
       e.dataset,
       e.name AS expectation,
       e.passed_records,
       e.failed_records
FROM ${catalog}.${ops_schema}.event_log_all
LATERAL VIEW explode(
  from_json(details:flow_progress.data_quality.expectations,
            'array<struct<name:string,dataset:string,passed_records:bigint,failed_records:bigint>>')) x AS e
WHERE event_type = 'flow_progress'
  AND details:flow_progress.data_quality.expectations IS NOT NULL;

CREATE OR REPLACE VIEW ${catalog}.${ops_schema}.v_errors
COMMENT 'Every ERROR event, with the full error detail.'
AS
SELECT origin.pipeline_name,
       origin.update_id,
       origin.flow_name,
       timestamp,
       message,
       CAST(error AS STRING) AS error_detail
FROM ${catalog}.${ops_schema}.event_log_all
WHERE level = 'ERROR';

SELECT pipeline_name, flow_name, technique FROM ${catalog}.${ops_schema}.v_refresh_technique_latest ORDER BY ALL;
