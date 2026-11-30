-- A calendar with a fixed range. The range is written into the query, so
-- the result never changes and downstream tables have nothing to recompute.
-- Extend the range by editing the two dates.
--
-- Don't build the range from current_date(): the table then changes every
-- day, and every table that joins to it recomputes too. The gold_pitfalls
-- pipeline has that version, for comparison.
CREATE OR REFRESH MATERIALIZED VIEW dim_date
COMMENT 'Calendar, 2020-01-01 to 2030-12-31. Fixed range.'
AS
SELECT calendar_date,
       year(calendar_date)                         AS calendar_year,
       quarter(calendar_date)                      AS calendar_quarter,
       month(calendar_date)                        AS calendar_month,
       date_format(calendar_date, 'MMMM')          AS month_name,
       trunc(calendar_date, 'MM')                  AS month_start,
       CAST(date_trunc('QUARTER', calendar_date) AS DATE) AS quarter_start,
       dayofweek(calendar_date) NOT IN (1, 7)      AS is_weekday
FROM (SELECT explode(sequence(DATE'2020-01-01', DATE'2030-12-31', INTERVAL 1 DAY)) AS calendar_date);
