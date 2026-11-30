-- Time entries valued at the rate in effect on the work date.
--
-- The rate lookup is an exact match on timekeeper, rate type and date
-- against the rate-by-day table, not a range join. The engagement is the
-- current version from the engagement pipeline (an as-of join on
-- valid_from / valid_to would give the version on the work date instead).
CREATE OR REFRESH MATERIALIZED VIEW fact_time_entry_valued (
  CONSTRAINT rate_found EXPECT (rate_amount IS NOT NULL),
  CONSTRAINT engagement_found EXPECT (engagement_name IS NOT NULL)
)
COMMENT 'Time entries with hours, rate and value, plus current engagement and client.'
AS
SELECT t.time_entry_id,
       t.timekeeper_id,
       t.engagement_id,
       t.work_date,
       t.rate_type,
       t.hours,
       r.rate_amount,
       CAST(t.hours * r.rate_amount AS DECIMAL(18,2)) AS value_amount,
       e.engagement_name,
       e.practice_area,
       e.client_id,
       e.client_name
FROM fact_time_entry t
LEFT JOIN fact_timekeeper_rate_detail r
  ON r.timekeeper_id = t.timekeeper_id
 AND r.rate_type = t.rate_type
 AND r.calendar_date = t.work_date
LEFT JOIN ${catalog}.${gold_schema}.dim_engagement e
  ON e.engagement_id = t.engagement_id
 AND e.is_current;
