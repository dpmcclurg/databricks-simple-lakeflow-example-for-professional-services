-- One row per timekeeper, rate type and day: the rate in effect that day.
--
-- This is the only range join in the model (date BETWEEN valid_from AND
-- valid_to), and it sits in its own table. Everything downstream joins to
-- it on an exact date instead, which is cheaper to refresh and easier to read.
--
-- The calendar comes from the conformed pipeline, so the range ends where
-- dim_date ends (2030-12-31) for the open-ended current rate.
CREATE OR REFRESH MATERIALIZED VIEW fact_timekeeper_rate_detail
COMMENT 'Rate in effect per timekeeper, rate type and calendar day.'
AS
SELECT r.timekeeper_id,
       r.rate_type,
       d.calendar_date,
       r.rate_amount
FROM dim_timekeeper_rate r
JOIN ${catalog}.${gold_schema}.dim_date d
  ON d.calendar_date >= r.valid_from
 AND (r.valid_to IS NULL OR d.calendar_date <= r.valid_to);
