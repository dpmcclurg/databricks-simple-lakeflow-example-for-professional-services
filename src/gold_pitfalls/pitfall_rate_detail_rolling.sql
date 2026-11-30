-- PITFALL (downstream effect): the same rate-by-day join as
-- fact_timekeeper_rate_detail, but against the rolling calendar above.
CREATE OR REFRESH MATERIALIZED VIEW pitfall_rate_detail_rolling
COMMENT 'PITFALL: rate by day joined to a current_date() calendar.'
AS
WITH rates AS (
  SELECT timekeeper_id, rate_type, rate_amount, effective_date AS valid_from,
         date_sub(LEAD(effective_date) OVER (PARTITION BY timekeeper_id, rate_type ORDER BY effective_date), 1) AS valid_to
  FROM ${catalog}.${silver_schema}.timekeeper_rate
)
SELECT r.timekeeper_id, r.rate_type, d.calendar_date, r.rate_amount
FROM rates r
JOIN pitfall_dim_date_rolling d
  ON d.calendar_date >= r.valid_from
 AND (r.valid_to IS NULL OR d.calendar_date <= r.valid_to);
