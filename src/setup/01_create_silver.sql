-- Silver tables: stand-ins for sources that ingestion has already cleaned.
--
-- Every table has row tracking and deletion vectors on. Row tracking is what
-- lets a materialized view refresh only the rows that changed; without it,
-- every refresh recomputes the whole view.
--
-- Only engagement has change data feed on. It is the one source that keeps
-- current state only, so gold builds its history from the change feed with
-- AUTO CDC. Materialized views don't need change data feed.

CREATE TABLE IF NOT EXISTS ${catalog}.${silver_schema}.client (
  client_id     INT        COMMENT 'Client key. Nullable on purpose: a scenario inserts a null key to show an expectation failing an update.',
  client_name   STRING,
  industry      STRING,
  region        STRING,
  is_deleted    BOOLEAN    COMMENT 'Soft delete flag. Gold filters these out.',
  updated_at    TIMESTAMP
)
COMMENT 'One row per client. Updated in place; soft deletes.'
TBLPROPERTIES (delta.enableRowTracking = true, delta.enableDeletionVectors = true);

CREATE TABLE IF NOT EXISTS ${catalog}.${silver_schema}.engagement (
  engagement_id         INT NOT NULL,
  client_id             INT,
  engagement_name       STRING,
  practice_area         STRING,
  engagement_partner_id INT       COMMENT 'Timekeeper who leads the engagement.',
  billing_type          STRING,
  status                STRING,
  open_date             DATE,
  close_date            DATE,
  updated_at            TIMESTAMP
)
COMMENT 'One row per engagement, current state only. Updated in place; hard deletes. Gold keeps the history.'
TBLPROPERTIES (delta.enableRowTracking = true, delta.enableDeletionVectors = true, delta.enableChangeDataFeed = true);

CREATE TABLE IF NOT EXISTS ${catalog}.${silver_schema}.engagement_budget (
  engagement_id  INT NOT NULL,
  budget_period  DATE NOT NULL  COMMENT 'First day of the budget quarter.',
  budget_hours   DECIMAL(12,2),
  budget_amount  DECIMAL(18,2),
  updated_at     TIMESTAMP
)
COMMENT 'One row per engagement per budget quarter. Restatable: amounts are updated in place.'
TBLPROPERTIES (delta.enableRowTracking = true, delta.enableDeletionVectors = true);

CREATE TABLE IF NOT EXISTS ${catalog}.${silver_schema}.timekeeper (
  timekeeper_id    INT NOT NULL,
  timekeeper_name  STRING,
  title            STRING,
  office           STRING,
  hire_date        DATE,
  is_active        BOOLEAN,
  updated_at       TIMESTAMP
)
COMMENT 'One row per timekeeper (anyone who records time). Updated in place.'
TBLPROPERTIES (delta.enableRowTracking = true, delta.enableDeletionVectors = true);

CREATE TABLE IF NOT EXISTS ${catalog}.${silver_schema}.timekeeper_rate (
  timekeeper_id   INT NOT NULL,
  rate_type       STRING NOT NULL COMMENT 'STANDARD, DISCOUNTED or PREMIUM.',
  effective_date  DATE NOT NULL   COMMENT 'The rate applies from this date until the next effective date.',
  rate_amount     DECIMAL(12,2),
  updated_at      TIMESTAMP
)
COMMENT 'Effective-dated hourly rates. Silver already keeps the history: a new rate is a new row.'
TBLPROPERTIES (delta.enableRowTracking = true, delta.enableDeletionVectors = true);

CREATE TABLE IF NOT EXISTS ${catalog}.${silver_schema}.time_entry (
  time_entry_id  BIGINT NOT NULL,
  timekeeper_id  INT,
  engagement_id  INT,
  work_date      DATE,
  hours          DECIMAL(6,2),
  rate_type      STRING,
  narrative      STRING,
  posted_at      TIMESTAMP
)
COMMENT 'One row per time entry. Appended; occasionally purged or corrected in the source.'
TBLPROPERTIES (delta.enableRowTracking = true, delta.enableDeletionVectors = true);

CREATE TABLE IF NOT EXISTS ${catalog}.${silver_schema}.load_control (
  source_table  STRING NOT NULL,
  load_id       BIGINT NOT NULL,
  status        STRING NOT NULL COMMENT 'RUNNING, COMPLETE or FAILED.',
  started_at    TIMESTAMP,
  completed_at  TIMESTAMP
)
COMMENT 'One row per source load, written by ingestion. The jobs read the latest load per source before they run.'
TBLPROPERTIES (delta.enableRowTracking = true, delta.enableDeletionVectors = true);
