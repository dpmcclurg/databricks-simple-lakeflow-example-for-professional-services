-- Current timekeepers (Type 1). Shared by every domain, so it lives in the
-- conformed pipeline rather than in any one domain's pipeline.
CREATE OR REFRESH MATERIALIZED VIEW dim_timekeeper (
  CONSTRAINT timekeeper_id_not_null EXPECT (timekeeper_id IS NOT NULL) ON VIOLATION FAIL UPDATE
)
COMMENT 'Current timekeepers. Type 1.'
AS
SELECT timekeeper_id,
       timekeeper_name,
       title,
       office,
       hire_date,
       is_active
FROM ${catalog}.${silver_schema}.timekeeper;
