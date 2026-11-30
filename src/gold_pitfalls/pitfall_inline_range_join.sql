-- PITFALL: the range join written inline, inside a larger aggregate.
--
-- Valuing time with "work_date BETWEEN valid_from AND valid_to" in the same
-- query as the window function and the GROUP BY gives the refresh planner
-- one large plan to reason about. Compare with the gold_time pipeline: the
-- range join sits alone in fact_timekeeper_rate_detail and the valued fact
-- joins on an exact date.
CREATE OR REFRESH MATERIALIZED VIEW pitfall_inline_range_join
COMMENT 'PITFALL: range join + window + aggregate in one query.'
AS
WITH rates AS (
  SELECT timekeeper_id, rate_type, rate_amount, effective_date AS valid_from,
         date_sub(LEAD(effective_date) OVER (PARTITION BY timekeeper_id, rate_type ORDER BY effective_date), 1) AS valid_to
  FROM ${catalog}.${silver_schema}.timekeeper_rate
)
SELECT t.engagement_id,
       trunc(t.work_date, 'MM')        AS work_month,
       SUM(t.hours)                    AS hours,
       SUM(t.hours * r.rate_amount)    AS value_amount
FROM ${catalog}.${silver_schema}.time_entry t
JOIN rates r
  ON r.timekeeper_id = t.timekeeper_id
 AND r.rate_type = t.rate_type
 AND t.work_date >= r.valid_from
 AND (r.valid_to IS NULL OR t.work_date <= r.valid_to)
GROUP BY t.engagement_id, trunc(t.work_date, 'MM');
