-- =====================================================================
-- Analytic views (the reporting layer)
-- All views cover U.S. residents in the 50 states, DC and NYC; territories
-- and non-residents are excluded so rates have a matching population.
-- =====================================================================

-- Weekly national series per trend condition.
CREATE OR REPLACE VIEW dw.v_condition_weekly AS
SELECT dd.trend_condition,
       dd.category_name,
       d.date_key, d.mmwr_year, d.mmwr_week, d.week_start, d.month_num, d.season,
       sum(f.case_count) AS cases
FROM dw.fact_weekly_cases f
JOIN dw.dim_disease dd  USING (disease_key)
JOIN dw.dim_date d      USING (date_key)
JOIN dw.dim_location l  USING (location_key)
WHERE dd.trend_condition IS NOT NULL
  AND l.state_name IS NOT NULL
GROUP BY 1, 2, 3, 4, 5, 6, 7, 8;

-- Annual totals and year-over-year change.
CREATE OR REPLACE VIEW dw.v_condition_yearly AS
SELECT trend_condition,
       category_name,
       mmwr_year,
       sum(cases) AS cases,
       round(100.0 * (sum(cases) - lag(sum(cases)) OVER w)
             / NULLIF(lag(sum(cases)) OVER w, 0), 1) AS yoy_pct
FROM dw.v_condition_weekly
GROUP BY 1, 2, 3
WINDOW w AS (PARTITION BY trend_condition ORDER BY mmwr_year);

-- Seasonal index: each month's share of the year's cases, averaged over
-- 2022-2025, scaled so 1.0 = an average month. Index 2.0 = twice the cases
-- of a typical month.
CREATE OR REPLACE VIEW dw.v_seasonal_index AS
WITH monthly AS (
    SELECT trend_condition, category_name, mmwr_year, month_num, sum(cases) AS cases
    FROM dw.v_condition_weekly
    GROUP BY 1, 2, 3, 4
), shares AS (
    SELECT *, cases::numeric / NULLIF(sum(cases) OVER (PARTITION BY trend_condition, mmwr_year), 0) AS share
    FROM monthly
)
SELECT trend_condition, category_name, month_num,
       round(avg(share) * 12, 2) AS seasonal_index,
       sum(cases)                AS cases_all_years
FROM shares
GROUP BY 1, 2, 3;

-- One row per condition: peak month and how seasonal it is.
CREATE OR REPLACE VIEW dw.v_seasonality_summary AS
SELECT DISTINCT ON (trend_condition)
       trend_condition,
       category_name,
       to_char(make_date(2000, month_num, 1), 'Mon') AS peak_month,
       seasonal_index                                AS peak_index,
       round(max(seasonal_index) OVER p / NULLIF(min(seasonal_index) OVER p, 0), 1) AS peak_to_trough,
       sum(cases_all_years) OVER p                   AS total_cases_2022_2025
FROM dw.v_seasonal_index
WINDOW p AS (PARTITION BY trend_condition)
ORDER BY trend_condition, seasonal_index DESC;

-- State incidence per 100,000 residents (NYC rolled into New York State).
CREATE OR REPLACE VIEW dw.v_state_incidence AS
WITH cases AS (
    SELECT l.state_name, dd.trend_condition, d.mmwr_year, sum(f.case_count) AS cases
    FROM dw.fact_weekly_cases f
    JOIN dw.dim_disease dd USING (disease_key)
    JOIN dw.dim_date d     USING (date_key)
    JOIN dw.dim_location l USING (location_key)
    WHERE dd.trend_condition IS NOT NULL AND l.state_name IS NOT NULL
    GROUP BY 1, 2, 3
)
SELECT c.state_name, l.region_name, c.trend_condition, c.mmwr_year, c.cases, p.population,
       round(100000.0 * c.cases / p.population, 2) AS rate_per_100k
FROM cases c
JOIN ops.jurisdiction j            ON j.jurisdiction_name = c.state_name
JOIN ops.jurisdiction_population p ON p.jurisdiction_id = j.jurisdiction_id AND p.year = c.mmwr_year
JOIN dw.dim_location l             ON l.location_key = j.jurisdiction_id;

-- Data quality: share of jurisdiction-weeks flagged "unavailable" or "not reportable".
CREATE OR REPLACE VIEW dw.v_reporting_completeness AS
SELECT l.jurisdiction_name,
       l.jurisdiction_type,
       count(*)                                                 AS cells,
       round(100.0 * avg((r.flag_code = 'U')::int), 2)          AS pct_unavailable,
       round(100.0 * avg((r.flag_code = 'N')::int), 2)          AS pct_not_reportable
FROM ops.weekly_case_report r
JOIN dw.dim_location l ON l.location_key = r.jurisdiction_id
GROUP BY 1, 2;
