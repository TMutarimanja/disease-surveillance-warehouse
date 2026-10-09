-- =====================================================================
-- Load the star schema from ops
-- =====================================================================
TRUNCATE dw.fact_weekly_cases, dw.dim_date, dw.dim_location, dw.dim_disease;

-- Weeks are assigned to the month containing their Wednesday, so a week
-- straddling two months lands where most of its days fall.
INSERT INTO dw.dim_date
SELECT mmwr_year * 100 + mmwr_week,
       mmwr_year,
       mmwr_week,
       week_start,
       extract(month FROM week_start + 3)::smallint,
       to_char(week_start + 3, 'Mon'),
       extract(quarter FROM week_start + 3)::smallint,
       CASE WHEN extract(month FROM week_start + 3) IN (12, 1, 2) THEN 'Winter'
            WHEN extract(month FROM week_start + 3) IN (3, 4, 5)  THEN 'Spring'
            WHEN extract(month FROM week_start + 3) IN (6, 7, 8)  THEN 'Summer'
            ELSE 'Fall' END
FROM ops.mmwr_week;

INSERT INTO dw.dim_location
SELECT j.jurisdiction_id,
       j.jurisdiction_name,
       j.jurisdiction_type,
       CASE WHEN j.jurisdiction_type IN ('state', 'district') THEN j.jurisdiction_name
            WHEN j.jurisdiction_type = 'city' THEN p.jurisdiction_name END,
       dv.division_name,
       r.region_name
FROM ops.jurisdiction j
LEFT JOIN ops.jurisdiction p     ON p.jurisdiction_id = j.parent_id
LEFT JOIN ops.census_division dv ON dv.division_code = j.division_code
LEFT JOIN ops.census_region r    ON r.region_code = dv.region_code;

INSERT INTO dw.dim_disease
SELECT d.disease_id, d.nndss_label, d.condition_name, d.case_status, c.category_name, d.trend_condition
FROM ops.disease d
JOIN ops.disease_category c USING (category_id);

INSERT INTO dw.fact_weekly_cases
SELECT r.mmwr_year * 100 + r.mmwr_week,
       r.jurisdiction_id,
       r.disease_id,
       r.case_count,
       r.case_count IS NOT NULL
FROM ops.weekly_case_report r;

ANALYZE dw.fact_weekly_cases;

SELECT 'dim_date' AS tbl, count(*) FROM dw.dim_date
UNION ALL SELECT 'dim_location', count(*) FROM dw.dim_location
UNION ALL SELECT 'dim_disease', count(*) FROM dw.dim_disease
UNION ALL SELECT 'fact_weekly_cases', count(*) FROM dw.fact_weekly_cases;
