-- Readiness check: the first task of each domain job.
--
-- Ingestion writes one load_control row per source load. A table update
-- trigger says "silver changed"; this check says "and the loads that changed
-- it are finished". If the latest load of any source the job reads isn't
-- COMPLETE, the task fails and the pipelines after it don't run.
--
-- ${sources} is the task's comma-separated list of silver tables.
WITH wanted AS (
  SELECT explode(split('${sources}', ',')) AS source_table
),
latest AS (
  SELECT source_table, max_by(status, load_id) AS status
  FROM ${catalog}.${silver_schema}.load_control
  GROUP BY source_table
),
state AS (
  SELECT w.source_table, coalesce(l.status, 'MISSING') AS status
  FROM wanted w
  LEFT JOIN latest l ON l.source_table = w.source_table
)
SELECT CASE
         WHEN count_if(status <> 'COMPLETE') = 0
           THEN concat('PASS: latest load complete for ', array_join(collect_list(source_table), ', '))
         ELSE raise_error(concat('Not ready: ',
                array_join(collect_list(CASE WHEN status <> 'COMPLETE' THEN concat(source_table, ' is ', status) END), ', ')))
       END AS result
FROM state;
