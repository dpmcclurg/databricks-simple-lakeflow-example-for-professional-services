-- S3. A client is renamed; none of its engagements change.
-- Expect: every current engagement of that client shows the new name in
-- dim_engagement, and the engagement history gets no new versions.
-- Then run: gold_engagement_job
-- @change
UPDATE ${catalog}.${silver_schema}.client
SET client_name = 'Renamed Client Holdings', updated_at = current_timestamp()
WHERE client_id = 7;
-- @check
WITH renamed AS (
  SELECT updated_at AS renamed_at FROM ${catalog}.${silver_schema}.client WHERE client_id = 7
),
current_engagements AS (
  SELECT count(*) AS engagements, count_if(client_name <> 'Renamed Client Holdings') AS old_name
  FROM ${catalog}.${gold_schema}.dim_engagement
  WHERE client_id = 7 AND is_current
),
new_versions AS (
  SELECT count(*) AS versions_after_rename
  FROM ${catalog}.${gold_schema}.dim_engagement_history h CROSS JOIN renamed r
  WHERE h.client_id = 7 AND h.__START_AT > r.renamed_at
)
SELECT CASE
         WHEN c.engagements > 0 AND c.old_name = 0 AND n.versions_after_rename = 0
           THEN concat('PASS: ', c.engagements, ' engagements show the new name; no new engagement versions')
         ELSE raise_error(concat('FAIL: ', c.old_name, ' of ', c.engagements, ' engagements show the old name; ',
                                 n.versions_after_rename, ' new versions'))
       END AS result
FROM current_engagements c CROSS JOIN new_versions n;
