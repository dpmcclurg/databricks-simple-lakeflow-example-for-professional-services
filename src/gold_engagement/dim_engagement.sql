-- Engagements with their client's current attributes.
--
-- The history comes from this pipeline; dim_client comes from the conformed
-- pipeline. Because this is a materialized view over both, a client rename
-- reaches every engagement of that client on the next refresh, with no
-- change to any engagement and no custom code to find the affected rows.
CREATE OR REFRESH MATERIALIZED VIEW dim_engagement (
  CONSTRAINT engagement_id_not_null EXPECT (engagement_id IS NOT NULL) ON VIOLATION FAIL UPDATE,
  CONSTRAINT client_found EXPECT (client_name IS NOT NULL)
)
COMMENT 'Every engagement version with current client attributes. is_current marks the open version.'
AS
SELECT h.engagement_id,
       h.engagement_name,
       h.practice_area,
       h.billing_type,
       h.status,
       h.open_date,
       h.close_date,
       h.engagement_partner_id,
       h.client_id,
       c.client_name,
       c.industry           AS client_industry,
       c.region             AS client_region,
       h.__START_AT         AS valid_from,
       h.__END_AT           AS valid_to,
       h.__END_AT IS NULL   AS is_current
FROM dim_engagement_history h
LEFT JOIN ${catalog}.${gold_schema}.dim_client c
  ON c.client_id = h.client_id;
