# Capability map: a hand-built gold framework on Lakeflow

Many teams build gold with a framework of their own: a config table that lists each target, its sources and its load order; generated `MERGE` statements; a change-tracking column on every source; a queue and a scheduler loop; an "is the source ready" check; and an audit table. Each of those has a platform feature that does the same job. This table maps them, and points to where this repo shows each one.

| Framework part | What it does | On Lakeflow | In this repo |
|---|---|---|---|
| Dependency config (target, sources, order) | Decides what runs before what | The pipeline reads each table's `FROM` clause and orders the graph itself | Any `src/gold_*` folder; add a table with S15 |
| Change tracking (watermark columns, last-loaded timestamps) | Finds the source rows that changed | Row tracking on the source, plus incremental refresh of materialized views | `01_create_silver.sql`; S1, S5, S7 |
| Generated `MERGE` / SCD Type 1 code | Applies changes to the target | A materialized view: write the `SELECT`, the platform maintains the result | `dim_client`, `fact_engagement_budget` |
| SCD Type 2 code | Closes old versions, opens new ones | `AUTO CDC ... STORED AS SCD TYPE 2` | `dim_engagement_history`; S2, S4 |
| Effective-date logic for sources that already keep history | Works out each period's end date | `LEAD()` in a materialized view | `dim_timekeeper_rate`; S5, S6 |
| "Find every row affected by a dimension change" code | Re-points facts after a lookup changes | A materialized view over the join; the refresh finds them | `dim_engagement`; S3 |
| Keep-as-posted logic | Never removes a loaded fact | A streaming table (append only) | `fact_time_entry`; S8 |
| Queue and scheduler loop | Starts work when sources change | Job table update trigger, one run at a time, queueing on | `gold_engagement_job`, `gold_time_job`; S14 |
| Readiness gate | Waits until a source load is complete | A check task first in the job | `src/checks/load_complete.sql`; S12 |
| Partial-failure handling | Lets one domain carry on when shared dims fail | `run_if: AT_LEAST_ONE_SUCCESS`; the domain reads the last good dimension | `gold_engagement_job`; S13 |
| Data quality checks | Stops or flags bad rows | Expectations: fail the update, drop the row, or count it | Every pipeline; S11, S13 |
| Protection against accidental reloads | Stops a rebuild wiping history | `pipelines.reset.allowed = false` | `dim_engagement_history`; S10 |
| Audit / run log table | Records runs, row counts, failures | The pipeline event log, published to Unity Catalog | `src/ops/01_event_log_views.sql` |
| Run history and cost reporting | Trends over weeks | `system.lakeflow` and `system.billing` tables | `src/ops/02_system_table_views.sql` |
| Lineage documentation | Shows what feeds what | Unity Catalog lineage, automatic | Catalog Explorer; `v_lineage` |
| Semantic layer / shared measures | One definition of each measure | Metric views, created as the last step of each job | `src/metric_views/` |

What stays yours: the SQL for each table, the readiness rule (what "load complete" means for your sources), and the choice of which facts follow their source and which keep what was posted.
