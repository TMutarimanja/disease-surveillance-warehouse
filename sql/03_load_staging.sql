-- =====================================================================
-- Load raw extracts into staging (run with psql from the repo root)
-- =====================================================================
TRUNCATE staging.nndss_weekly, staging.state_population;

\copy staging.nndss_weekly FROM 'data/raw/nndss_weekly.csv' WITH (FORMAT csv, HEADER true)
\copy staging.state_population FROM 'data/reference/state_population.csv' WITH (FORMAT csv, HEADER true)

SELECT 'nndss_weekly' AS staged_table, count(*) AS rows FROM staging.nndss_weekly
UNION ALL
SELECT 'state_population', count(*) FROM staging.state_population;
