-- S13 fix. Remove the bad client row; the next run of gold_engagement_job succeeds.
-- @change
DELETE FROM ${catalog}.${silver_schema}.client WHERE client_id IS NULL;
-- @check
SELECT count(*) AS null_key_clients FROM ${catalog}.${silver_schema}.client WHERE client_id IS NULL;
