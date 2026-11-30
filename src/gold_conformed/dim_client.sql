-- Current clients (Type 1). Soft-deleted rows are filtered out here, once,
-- so no fact or dimension downstream has to remember the flag.
--
-- A null key fails the update instead of loading a row nothing can join to.
-- When that happens, the engagement job still runs on the last good version
-- of this table (see run_if in resources/jobs.yml).
CREATE OR REFRESH MATERIALIZED VIEW dim_client (
  CONSTRAINT client_id_not_null EXPECT (client_id IS NOT NULL) ON VIOLATION FAIL UPDATE
)
COMMENT 'Current clients. Type 1; soft deletes removed.'
AS
SELECT client_id,
       client_name,
       industry,
       region,
       updated_at
FROM ${catalog}.${silver_schema}.client
WHERE coalesce(is_deleted, false) = false;
