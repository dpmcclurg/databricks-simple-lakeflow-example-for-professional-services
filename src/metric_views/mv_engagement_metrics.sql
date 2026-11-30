-- Engagement budget metrics: the last step of the engagement job.
-- Measures are defined once here; any dashboard, Genie space or SQL query
-- groups them by whatever fields it needs with MEASURE().
CREATE OR REPLACE VIEW ${catalog}.${platinum_schema}.mv_engagement_metrics
WITH METRICS
LANGUAGE YAML
AS $$
version: 1.1
comment: Budget hours and amounts by engagement, client and quarter. Current engagement version only.
source: ${catalog}.${gold_schema}.fact_engagement_budget
joins:
  - name: engagement
    source: >-
      SELECT * FROM ${catalog}.${gold_schema}.dim_engagement WHERE is_current
    on: source.engagement_id = engagement.engagement_id
fields:
  - name: Budget quarter
    expr: budget_period
    comment: First day of the budget quarter.
  - name: Budget year
    expr: year(budget_period)
  - name: Engagement
    expr: engagement.engagement_name
  - name: Practice area
    expr: engagement.practice_area
  - name: Billing type
    expr: engagement.billing_type
  - name: Engagement status
    expr: engagement.status
  - name: Client
    expr: engagement.client_name
  - name: Client industry
    expr: engagement.client_industry
measures:
  - name: Budget hours
    expr: SUM(budget_hours)
  - name: Budget amount
    expr: SUM(budget_amount)
  - name: Engagements
    expr: COUNT(DISTINCT engagement_id)
  - name: Budget rate
    expr: MEASURE(`Budget amount`) / NULLIF(MEASURE(`Budget hours`), 0)
    comment: Budget amount per budget hour, at whatever grain you group by.
$$;

SELECT `Budget year`, `Practice area`, MEASURE(`Budget hours`) AS budget_hours, MEASURE(`Budget amount`) AS budget_amount
FROM ${catalog}.${platinum_schema}.mv_engagement_metrics
GROUP BY ALL
ORDER BY ALL
LIMIT 20;
