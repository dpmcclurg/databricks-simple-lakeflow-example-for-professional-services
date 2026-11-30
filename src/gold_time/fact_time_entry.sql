-- Time entries as posted. A streaming table only ever appends: once a row
-- is loaded, a purge or correction in silver doesn't remove or change it
-- here (skipChangeCommits ignores silver's update and delete commits).
--
-- Use this shape for facts that must keep what was reported. Use a
-- materialized view (like fact_engagement_budget) for facts that should
-- follow the source.
CREATE OR REFRESH STREAMING TABLE fact_time_entry (
  CONSTRAINT time_entry_keys_not_null EXPECT (timekeeper_id IS NOT NULL AND engagement_id IS NOT NULL AND work_date IS NOT NULL),
  CONSTRAINT hours_not_negative EXPECT (hours >= 0) ON VIOLATION DROP ROW
)
COMMENT 'Time entries as posted. Append only; silver purges and corrections do not change loaded rows.'
AS
SELECT time_entry_id,
       timekeeper_id,
       engagement_id,
       work_date,
       CAST(hours AS DECIMAL(6,2)) AS hours,
       rate_type,
       narrative,
       posted_at
FROM STREAM ${catalog}.${silver_schema}.time_entry WITH (skipChangeCommits = true);
