-- Rate history from a source that already keeps it.
--
-- Silver has one row per timekeeper, rate type and effective date, so
-- there's nothing to capture: the end of each rate period is the day before
-- the next effective date. LEAD() finds it. No AUTO CDC needed.
--
-- PARTITION BY lets the refresh recompute only the timekeepers and rate
-- types that changed; a window over the whole table would recompute it all.
CREATE OR REFRESH MATERIALIZED VIEW dim_timekeeper_rate (
  CONSTRAINT rate_key_not_null EXPECT (timekeeper_id IS NOT NULL AND rate_type IS NOT NULL AND valid_from IS NOT NULL) ON VIOLATION FAIL UPDATE,
  CONSTRAINT rate_positive EXPECT (rate_amount > 0)
)
COMMENT 'Hourly rate periods. valid_to is null for the open-ended current rate.'
AS
SELECT timekeeper_id,
       rate_type,
       CAST(rate_amount AS DECIMAL(12,2)) AS rate_amount,
       effective_date                     AS valid_from,
       date_sub(LEAD(effective_date) OVER (PARTITION BY timekeeper_id, rate_type ORDER BY effective_date), 1) AS valid_to
FROM ${catalog}.${silver_schema}.timekeeper_rate;
