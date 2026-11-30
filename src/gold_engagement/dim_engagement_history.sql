-- Engagement history (SCD Type 2) from a source that keeps current state only.
--
-- Silver engagement is updated in place and rows are hard-deleted, so the
-- history has to be captured as changes happen. The change data feed on the
-- silver table lists every insert, update and delete; AUTO CDC turns that
-- into versions with __START_AT and __END_AT. A delete closes the current
-- version and adds no new one.
--
-- The history can't be rebuilt from silver (silver no longer has the old
-- values), so a full refresh is blocked with pipelines.reset.allowed = false.

-- The change feed, without the "before" image of each update.
CREATE TEMPORARY VIEW engagement_changes AS
SELECT *
FROM STREAM ${catalog}.${silver_schema}.engagement WITH (readChangeFeed = true)
WHERE _change_type <> 'update_preimage';

CREATE OR REFRESH STREAMING TABLE dim_engagement_history
COMMENT 'Every version of every engagement. __END_AT IS NULL is the current version.'
TBLPROPERTIES (pipelines.reset.allowed = false);

CREATE FLOW dim_engagement_history_cdc AS AUTO CDC INTO dim_engagement_history
FROM STREAM(engagement_changes)
KEYS (engagement_id)
APPLY AS DELETE WHEN _change_type = 'delete'
SEQUENCE BY _commit_timestamp
COLUMNS * EXCEPT (_change_type, _commit_version, _commit_timestamp)
STORED AS SCD TYPE 2;
