-- PITFALL: a calendar built from current_date().
--
-- The result depends on the day the refresh runs, so the view can't be
-- maintained incrementally, and it changes every day. The rate-by-day table
-- below joins to it, so it recomputes every day too, even when no rate
-- changed. Compare with dim_date in gold_conformed.
CREATE OR REFRESH MATERIALIZED VIEW pitfall_dim_date_rolling
COMMENT 'PITFALL: calendar from current_date(). Recomputes every refresh.'
AS
SELECT calendar_date,
       year(calendar_date) AS calendar_year,
       current_date()      AS as_of_date
FROM (SELECT explode(sequence(DATE'2022-01-01', date_add(current_date(), 365 * 4), INTERVAL 1 DAY)) AS calendar_date);
