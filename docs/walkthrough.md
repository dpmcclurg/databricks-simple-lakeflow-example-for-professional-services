# Walkthrough

A demo of the whole pattern in about an hour, after the first deploy (which runs the setup job). Each step has what to run, what to show, and one or two sentences that explain it.

Commands assume you set the catalog in `.databricks/bundle/<target>/variable-overrides.json` and pass your profile. `scenario X change` is short for:

```bash
databricks bundle run gold_on_lakeflow_scenario --params scenario=X,step=change
```

## 1. The shape (5 minutes)

**Show:** Jobs & Pipelines. Open `gold_conformed`, `gold_engagement` and `gold_time`, and their graphs.

> Each pipeline is a folder of SQL files, one table per file. The pipeline reads each `FROM` clause and works out the order, so there's no dependency list to keep. Shared dimensions sit in their own pipeline; each domain gets one pipeline and one job.

**Show:** `src/gold_conformed/dim_client.sql`.

> A materialized view is just the `SELECT`. There's no `MERGE`: on each run the platform works out which source rows changed and updates only what they affect.

## 2. Nothing changed, nothing done (5 minutes)

**Run:** `gold_engagement_job` and `gold_time_job`, twice. Then `scenario s01_no_change check`, or open the dashboard.

> The second run had nothing to do, and the event log says so: every table reports `NO_OP`. That's the refresh decision a custom framework makes with watermarks, made by the platform and written down for you.

## 3. History from a source that forgets (10 minutes)

**Run:** `scenario s02_engagement_attribute_change change`, then `gold_engagement_job`, then `check`.

**Show:** `dim_engagement_history` for engagement 1001: two versions, `__START_AT` and `__END_AT`.

> Silver keeps only the current engagement, so the history has to be captured as it changes. The change data feed lists every change; `AUTO CDC` turns it into versions. A full refresh of this table is blocked, because silver can't give the old values back.

**Run:** `scenario s03_client_rename change`, `gold_engagement_job`, `check`.

> The client was renamed and no engagement changed, yet every engagement of that client now shows the new name. `dim_engagement` is a view over the history and the client dimension, so the refresh finds the affected rows itself. That's the code a framework usually needs most and tests least.

**Optional:** `s04_engagement_delete` (a delete closes the version) and S10:

```bash
databricks bundle run gold_engagement --full-refresh dim_engagement_history
```

## 4. Rates: history from a source that remembers (10 minutes)

**Show:** `src/gold_time/dim_timekeeper_rate.sql` and `fact_timekeeper_rate_detail.sql`.

> Silver already keeps every rate with its effective date, so there's nothing to capture. `LEAD()` gives each period its end date. The one range join, date between start and end, sits alone in the rate-by-day table, and everything after it joins on an exact date.

**Run:** `scenario s05_rate_correction change`, `gold_time_job`, `check`. The check's second result shows the refresh technique for each rate table.

> A correction to a 2025 rate reached the rate dimension, all 365 days of 2025, and every time entry valued at that rate, without a line of change-handling code.

**Optional:** `s06_future_rate` (the previous period closes the day before the new rate starts).

## 5. Facts that follow, facts that keep (5 minutes)

**Run:** `s07_budget_restatement` with `gold_engagement_job`, and `s08_time_entry_purge` with `gold_time_job`.

> Budgets are restated, so the budget fact is a materialized view and follows silver. Time entries must stay as posted, so that fact is a streaming table: it only appends, and a purge in silver doesn't remove the row.

## 6. Quality rules (5 minutes)

**Run:** `scenario s11_bad_rows change`, `gold_time_job`, `check`.

> Three kinds of rule: fail the update (null keys in a dimension), drop the row (negative hours), or keep the row and count it (a time entry with no rate). The counts land in the event log, per rule and per run.

## 7. Jobs: start on change, wait for the load, carry on when shared dims fail (10 minutes)

**Show:** `gold_engagement_job` in the UI: the trigger, then `load_complete`, `gold_conformed`, `gold_engagement`, `metric_views`.

**Run:** `scenario s12_load_incomplete change`, then `gold_engagement_job`.

> The trigger says silver changed; the first task asks whether the load that changed it finished. It didn't, so nothing ran. `s12_fix` completes the load and the next run picks up the change.

**Run:** `scenario s13_conformed_failure change`, then `gold_engagement_job`, then `check`.

> A bad client row failed the conformed pipeline. The engagement pipeline still ran, on the last good client dimension, because its task runs if at least one upstream task succeeded. The job still ends failed, so nobody misses it, and the error alert fires. Run `s13_fix` afterwards.

**Optional (S14):** redeploy with `--var trigger_pause_status=UNPAUSED`, run `scenario s14_trigger change`, and watch `gold_time_job` start about a minute later.

## 8. Operations (10 minutes)

**Show:** the `Gold on Lakeflow (operations)` dashboard.

> Every pipeline publishes its event log as a table. That log is the audit table: runs, rows written, the refresh technique and the reason for it, rule results, errors. The views in the ops schema just make it readable; the dashboard and the two alerts sit on those views.

**Show:** `v_refresh_technique_latest`, then the `full recompute` alert.

> If a table that used to refresh incrementally starts recomputing in full, something changed upstream or in its SQL. That's worth a look, not a page, so it's a separate alert.

**Show:** Catalog Explorer, `fact_time_entry_valued`, **Lineage**.

> Lineage crosses all three pipelines and into the metric views, at table and column level, with nothing to maintain.

**Show:** `v_job_runs` and `v_pipeline_cost` for trends over weeks.

## 9. What loses incremental refresh (5 minutes)

**Run:** the `gold_pitfalls` pipeline twice, then `scenario s09_pitfalls check`.

> Each table here is a common way to lose incremental refresh: a calendar built from `current_date()` (and a rate table joined to it), a `SUM` over `DOUBLE`, and a range join written inline inside a larger aggregate. The event log shows each one recomputing in full, with the planner's reason. The gold tables do the same work without those choices.

## 10. Adding a table (5 minutes)

**Run:** copy `examples/fact_hours_by_month.sql` into `src/gold_time/`, `databricks bundle deploy`, then `gold_time_job`.

> One new file, no config change. The new table appears in the graph after its source.

## Reset

`databricks bundle destroy` removes what the bundle created: jobs, pipelines, the dashboard, alerts and warehouse, and the four schemas with every table in them, silver included. The catalog stays.
