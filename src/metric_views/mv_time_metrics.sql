-- Time and value metrics: the last step of the time job.
CREATE OR REPLACE VIEW ${catalog}.${platinum_schema}.mv_time_metrics
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
comment: Hours and value of time entries, at the rate in effect on the work date.
source: ${catalog}.${gold_schema}.fact_time_entry_valued
joins:
  - name: timekeeper
    source: ${catalog}.${gold_schema}.dim_timekeeper
    on: source.timekeeper_id = timekeeper.timekeeper_id
fields:
  - name: Work date
    expr: work_date
  - name: Work month
    expr: trunc(work_date, 'MM')
  - name: Work year
    expr: year(work_date)
  - name: Client
    expr: client_name
  - name: Engagement
    expr: engagement_name
  - name: Practice area
    expr: practice_area
  - name: Rate type
    expr: rate_type
  - name: Timekeeper
    expr: timekeeper.timekeeper_name
  - name: Title
    expr: timekeeper.title
  - name: Office
    expr: timekeeper.office
measures:
  - name: Hours
    expr: SUM(hours)
  - name: Value
    expr: SUM(value_amount)
  - name: Time entries
    expr: COUNT(1)
  - name: Effective rate
    expr: MEASURE(Value) / NULLIF(MEASURE(Hours), 0)
    comment: Value per hour, at whatever grain you group by.
  - name: Entries without a rate
    expr: COUNT_IF(rate_amount IS NULL)
$$;

SELECT `Work year`, `Title`, MEASURE(`Hours`) AS hours, MEASURE(`Value`) AS value, MEASURE(`Effective rate`) AS effective_rate
FROM ${catalog}.${platinum_schema}.mv_time_metrics
GROUP BY ALL
ORDER BY ALL
LIMIT 20;
