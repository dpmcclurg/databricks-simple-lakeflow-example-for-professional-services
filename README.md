# Gold on Lakeflow: a professional services example

A gold layer for a timekeeping model (clients, engagements, budgets, timekeepers, rates and time entries), built on Lakeflow Spark Declarative Pipelines and Lakeflow Jobs and deployed as a Databricks Asset Bundle. All data is synthetic.

It is for data engineers who have silver Delta tables and a hand-built gold framework (merge code, a dependency list, a scheduler loop, an audit table) and want to see what the platform does for them instead. [docs/capability-map.md](docs/capability-map.md) maps each part of a typical framework to the feature that replaces it.

## What it shows

| Pattern | Where |
|---|---|
| One pipeline for shared dimensions, one per gold domain | `gold_conformed`, `gold_engagement`, `gold_time` |
| Materialized views for current state; the platform works out what changed | `dim_client`, `dim_engagement`, `fact_engagement_budget`, ... |
| History from a source that keeps current state only: `AUTO CDC` over the change data feed | `dim_engagement_history` |
| History from a source that already keeps it: `LEAD()`, no `AUTO CDC` | `dim_timekeeper_rate` |
| The one range join, kept in its own table; everything else joins on an exact date | `fact_timekeeper_rate_detail`, `fact_time_entry_valued` |
| A fact kept as posted (append only) next to a fact that follows its source | `fact_time_entry`, `fact_engagement_budget` |
| Data quality rules that fail, drop or count | expectations in every pipeline |
| Jobs that start when silver changes, check the load finished, and keep going on the last good dimensions | `gold_engagement_job`, `gold_time_job` |
| Metric views as the last step of each job | `mv_engagement_metrics`, `mv_time_metrics` |
| The pipeline event log as the audit table: runs, rows, refresh technique, expectations, errors | `ops` schema, dashboard, two alerts |
| What loses incremental refresh, side by side with the version that keeps it | `gold_pitfalls` |

## The model

A firm bills **clients** for work on **engagements** (also called matters or projects). **Timekeepers** record **time entries** against engagements. Each timekeeper has hourly **rates** by rate type that change over time, and each engagement has a **budget** per quarter.

```mermaid
flowchart LR
  subgraph silver
    client; engagement["engagement (change feed)"]; engagement_budget; timekeeper; timekeeper_rate; time_entry
  end
  subgraph gold_conformed
    dim_client; dim_timekeeper; dim_date
  end
  subgraph gold_engagement
    dim_engagement_history; dim_engagement; fact_engagement_budget
  end
  subgraph gold_time
    dim_timekeeper_rate; fact_timekeeper_rate_detail; fact_time_entry; fact_time_entry_valued
  end
  subgraph platinum
    mv_engagement_metrics; mv_time_metrics
  end
  client --> dim_client
  timekeeper --> dim_timekeeper
  engagement -->|AUTO CDC| dim_engagement_history --> dim_engagement
  dim_client --> dim_engagement
  engagement_budget --> fact_engagement_budget
  timekeeper_rate --> dim_timekeeper_rate --> fact_timekeeper_rate_detail
  dim_date --> fact_timekeeper_rate_detail
  time_entry -->|append| fact_time_entry --> fact_time_entry_valued
  fact_timekeeper_rate_detail --> fact_time_entry_valued
  dim_engagement --> fact_time_entry_valued
  fact_engagement_budget --> mv_engagement_metrics
  dim_engagement --> mv_engagement_metrics
  fact_time_entry_valued --> mv_time_metrics
  dim_timekeeper --> mv_time_metrics
```

| Silver table | Rows | How it changes |
|---|---|---|
| `client` | 50 | Updated in place; soft delete flag `is_deleted` |
| `engagement` | 300 | Current state only; updated in place; hard deletes. Change data feed on |
| `engagement_budget` | 3,600 | One row per engagement per quarter; restatable |
| `timekeeper` | 120 | Updated in place |
| `timekeeper_rate` | 1,800 | One row per timekeeper, rate type (`STANDARD`, `DISCOUNTED`, `PREMIUM`) and effective date. New rate = new row |
| `time_entry` | 200,000 | Appended; occasionally purged or corrected |
| `load_control` | 6 | One row per source load; the readiness check reads it |

Every silver table has row tracking and deletion vectors on and is written with `MERGE` on a stable key. Row tracking is what lets a materialized view refresh only the rows that changed.

## Deploy

You need the Databricks CLI 1.14 or later (`databricks --version`), a workspace with serverless compute for jobs and pipelines, and an existing Unity Catalog catalog you can create schemas in. The bundle creates four schemas (`timekeeping_silver`, `_gold`, `_platinum`, `_ops`) and never creates or drops the catalog.

```bash
databricks bundle validate --var catalog=<catalog> --profile <profile>
databricks bundle deploy   --var catalog=<catalog> --profile <profile>
```

The first deploy also builds the data. It creates the schemas, pipelines and setup job, runs the setup job and waits for it (about 10 minutes on serverless, most of it pipeline start-up), and only then creates the two triggered jobs. A table update trigger can't be created on tables that don't exist yet, which is why they come last. The setup job creates and seeds silver, runs each pipeline once, and creates the metric views and the ops views. If it fails, the deploy fails and names the failed task; fix it and deploy again. Later deploys don't rerun it. To rebuild by hand, run `databricks bundle run gold_on_lakeflow_setup`.

The run is defined in [resources/job_runs.yml](resources/job_runs.yml) with the `job_runs` resource, which the Databricks CLI changelog marks experimental (direct deployment engine, CLI 1.12 and later).

Then, if you have `SELECT` on `system.lakeflow`, `system.billing` and `system.access`:

```bash
databricks bundle run gold_on_lakeflow_system_views --var catalog=<catalog> --profile <profile>
```

To skip `--var` on every command, put `{"catalog": "<catalog>"}` in `.databricks/bundle/<target>/variable-overrides.json`.

| Target | Use |
|---|---|
| `fevm` (default) | A shared copy; everyone in the workspace can run it |
| `dev` | Your own copy: names get a `[dev <you>]` prefix and schemas a `dev_<you>_` prefix |
| `prod` | The production shape, as a template: `/Workspace/Shared` root, triggers and alerts on. Set `run_as` to a service principal before using it |

Triggers and alert schedules are paused by default. Turn the triggers on with `--var trigger_pause_status=UNPAUSED` and the alerts with `--var alert_pause_status=UNPAUSED`.

## Check it worked

```bash
databricks bundle run gold_on_lakeflow_scenario --var catalog=<catalog> --params scenario=s00_expected_counts,step=check
```

Every row should say `PASS`: the silver counts above, `dim_date` 4,018 days, `fact_timekeeper_rate_detail` 1,183,320 rows (120 timekeepers x 3 rate types x every day from 2022-01-01 to 2030-12-31), and 200,000 valued time entries, each with a rate.

Then query a metric view:

```sql
SELECT `Work year`, `Title`, MEASURE(`Hours`), MEASURE(`Value`), MEASURE(`Effective rate`)
FROM <catalog>.timekeeping_platinum.mv_time_metrics
GROUP BY ALL ORDER BY ALL;
```

## Change tests

Each test changes silver, runs a job, and checks the result. A check returns `PASS` or fails the run with the reason.

```bash
databricks bundle run gold_on_lakeflow_scenario --params scenario=<name>,step=change
databricks bundle run <job>
databricks bundle run gold_on_lakeflow_scenario --params scenario=<name>,step=check
```

| Scenario | Change | Run | Expect |
|---|---|---|---|
| `s01_no_change` | None | both jobs, twice | Every gold materialized view reports `NO_OP` |
| `s02_engagement_attribute_change` | Engagement status changes | `gold_engagement_job` | Old version closed, new one open |
| `s03_client_rename` | Client renamed; no engagement changes | `gold_engagement_job` | Every engagement of that client shows the new name; no new history versions |
| `s04_engagement_delete` | Engagement hard-deleted | `gold_engagement_job` | Version closed, none opened; budget rows kept |
| `s05_rate_correction` | A 2025 rate corrected | `gold_time_job` | Rate, all 365 days, and every valued 2025 entry change |
| `s06_future_rate` | A 2027 rate added | `gold_time_job` | 2026 period ends 2026-12-31; new rate from 2027-01-01 |
| `s07_budget_restatement` | Budget amount restated | `gold_engagement_job` | Gold follows silver |
| `s08_time_entry_purge` | Time entry deleted in silver | `gold_time_job` | Entry kept in `fact_time_entry` |
| `s09_pitfalls` | None | `gold_pitfalls` pipeline, twice | Pitfall tables report a full recompute, with the reason |
| `s10` (no file) | Ask for a full refresh of `dim_engagement_history` | see below | Refused: `pipelines.reset.allowed = false` |
| `s11_bad_rows` | Negative hours; unknown rate type | `gold_time_job` | Negative row dropped and counted; the other loads with a null rate and is counted |
| `s12_load_incomplete`, then `s12_fix` | A load still `RUNNING`, plus an engagement change | `gold_engagement_job` | `load_complete` fails and nothing runs; after the fix the change arrives |
| `s13_conformed_failure`, then `s13_fix` | A client with a null key, plus an engagement change | `gold_engagement_job` | `gold_conformed` fails; `gold_engagement` still runs on the last good `dim_client` |
| `s14_trigger` | Rate change with triggers on | none (the trigger starts it) | `gold_time_job` starts about a minute later |
| S15 (no file) | Copy `examples/fact_hours_by_month.sql` into `src/gold_time/`, deploy | `gold_time_job` | The new table appears after its source; nothing else changes |

S10:

```bash
databricks bundle run gold_engagement --full-refresh dim_engagement_history
```

[docs/walkthrough.md](docs/walkthrough.md) runs these as a demo, with what to look at in the UI for each.

## Operations

Each pipeline publishes its event log to the `ops` schema (`event_log` in [resources/pipelines.yml](resources/pipelines.yml)). The log records what a custom audit table would: every update and how it ended, rows written per table, how each materialized view refreshed and why, expectation results, and errors. The setup job creates views over it:

| View | Answers |
|---|---|
| `v_pipeline_updates` | Did each pipeline run, when, and how did it end? |
| `v_flow_rows` | How many rows did each table write, upsert, delete or drop? |
| `v_refresh_technique`, `_latest` | Did each materialized view refresh incrementally (`ROW_BASED`, `NO_OP`, ...) or recompute, and what did the planner say? |
| `v_expectations` | Which rules failed, on which table, for how many rows? |
| `v_errors` | What broke, with the full error detail |
| `v_job_runs` | Job runs, how each was triggered and how it ended (`system.lakeflow`) |
| `v_pipeline_cost` | DBUs and list cost per pipeline per day (`system.billing`) |
| `v_lineage` | Which tables feed each gold and platinum table (`system.access`) |

The last three read system tables. The `gold_on_lakeflow_system_views` job creates them, and needs `SELECT` on `system.lakeflow`, `system.billing` and `system.access`. System tables arrive with up to about an hour of delay. Use the event log views for what just happened and the system table views for trends.

- **Dashboard** `Gold on Lakeflow (operations)`: last update per pipeline, refresh technique per table, rows written, expectation failures, errors.
- **Alerts**: `pipeline errors` (any `ERROR` event in the last hour) and `full recompute` (a gold materialized view that recomputed in full in the last day; a drift signal, not a page). Both notify the person who deployed the bundle.
- **Lineage**: open any gold table in Catalog Explorer and choose **Lineage**. The graph follows tables across all three pipelines and into the metric views. Seeing a pipeline in the graph needs `CAN VIEW` on it.
- By default only a pipeline's owner can read its event log. Grant `SELECT` on the `ops` views to share them.

## Release states

None of the features the bundle deploys carried a Beta or Preview label in the docs when this was written: serverless pipelines, materialized views and their incremental refresh, `AUTO CDC` with the separate `CREATE FLOW` form, expectations, table update triggers, `run_if`, publishing the event log to Unity Catalog, metric views, AI/BI dashboards, SQL alerts, the `system.lakeflow`, `system.billing` and `system.access` tables, and Unity Catalog lineage.

One CLI feature is marked experimental: the `job_runs` resource that runs setup during the first deploy. Without it, the first deploy would fail on the triggers. Not used here, because they were labeled Beta or Preview: the `pipeline_events` system table, `AUTO CDC` written inline in `CREATE STREAMING TABLE`, more than one trigger per job, change data feed from a materialized view.

## Not included

- Generating pipelines or jobs from a config file. Each domain is hand-written SQL; generating the wiring is a later option.
- Ingestion (bronze, Lakeflow Connect, Auto Loader). Silver is synthetic.
- `AUTO CDC FROM SNAPSHOT`, the option for sources that only send full snapshots.
- Performance at scale. The tests show which refresh technique ran, not how fast it is at production volume.
- CI/CD. A pipeline would run `databricks bundle validate` and `databricks bundle deploy -t prod` as a service principal.

## Layout

```
databricks.yml                 variables and targets (fevm, dev, prod)
resources/                     schemas, warehouse, pipelines, jobs, dashboard, alerts
src/setup/                     silver tables and synthetic data
src/gold_conformed/            dim_client, dim_timekeeper, dim_date
src/gold_engagement/           dim_engagement_history, dim_engagement, fact_engagement_budget
src/gold_time/                 dim_timekeeper_rate, fact_timekeeper_rate_detail, fact_time_entry, fact_time_entry_valued
src/gold_pitfalls/             what loses incremental refresh
src/checks/load_complete.sql   the readiness check
src/metric_views/              mv_engagement_metrics, mv_time_metrics
src/ops/                       views over the event logs and system tables
src/dashboards/                the operations dashboard
src/scenarios/                 change tests (change and check sections)
src/tools/run_sql.py           runs a .sql file with the bundle's names filled in
examples/                      a table to add for S15
docs/                          walkthrough, capability map
```

## License

MIT. See [LICENSE](LICENSE).
