# Agent guide

Context for coding agents (Claude Code, Genie Code, Cursor) working in this bundle.

## What this is

A gold layer for a professional services timekeeping model on Lakeflow Spark Declarative Pipelines and Lakeflow Jobs. See README.md for the model, the jobs, and the change tests.

## Rules the code must keep

- **One pipeline per domain.** Shared dimensions go in `gold_conformed`; domain tables in `gold_engagement` or `gold_time`. A table belongs to exactly one pipeline. Another pipeline reads it by its full name (`${catalog}.${gold_schema}.<table>`).
- **Materialized views by default.** Use a streaming table only for history (`AUTO CDC`) or for a fact kept as posted (append only).
- **History:** `AUTO CDC ... STORED AS SCD TYPE 2` only where silver keeps current state only. Where silver already keeps effective-dated rows, derive `valid_to` with `LEAD() OVER (PARTITION BY ...)`.
- **`dim_engagement_history` keeps `pipelines.reset.allowed = false`.** Its history can't be rebuilt from silver.
- **Keep incremental refresh.** No `current_date()` or `current_timestamp()` in a `SELECT` list; money and hours stay `DECIMAL`; window functions have `PARTITION BY`; a range join sits alone in its own table, and other tables join on exact keys. `src/gold_pitfalls/` shows each of these broken, on purpose; leave it broken.
- **`dim_date` has a fixed range.** Change the range by editing its two dates.
- **Silver tables keep row tracking and deletion vectors on.** Only `engagement` has change data feed.
- **Names come from configuration.** Pipelines and SQL tasks use `${catalog}`, `${silver_schema}`, `${gold_schema}`, `${platinum_schema}`, `${ops_schema}`. Never hard-code a catalog or schema.

## Where things go

- A new gold table: a `.sql` file in the domain's `src/gold_<domain>/` folder, one table per file, named after the table. The pipeline picks it up on deploy (glob library); there's no dependency list to edit.
- A new SQL task (check, metric view, scenario): a `.sql` file run by `src/tools/run_sql.py`. Statements end with `;` at the end of a line; scenarios have `-- @change` and `-- @check` sections.
- New jobs, alerts, dashboards: YAML in `resources/`.
- Keep `resources/job_runs.yml` and the `lifecycle.depends_on` on the two triggered jobs: a table update trigger can't be created before its tables exist, so the first deploy runs setup before it creates those jobs.
- No `grants` blocks in the bundle. Bundle grants replace every grant on the object.

## How to work

1. Read the relevant file and README section before changing anything.
2. Show the change and explain it in two or three sentences before deploying.
3. `databricks bundle validate`, then `deploy`, then `run`. Always pass `--profile` and `--var catalog=<catalog>` (or set the catalog in `.databricks/bundle/<target>/variable-overrides.json`).
4. Prove it: run the matching scenario with `step=check`, and look at `v_refresh_technique_latest` for any materialized view you touched.

## Don't

- Don't full-refresh `fact_time_entry` or `dim_engagement_history`; both hold rows silver no longer has.
- Don't add secrets, tokens, workspace URLs, IDs, or real customer data.
