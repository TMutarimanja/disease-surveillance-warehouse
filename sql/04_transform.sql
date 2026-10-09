-- =====================================================================
-- Transform staging -> ops (cleaning, conforming, validation)
-- =====================================================================

-- ---------- jurisdictions ------------------------------------------
INSERT INTO ops.jurisdiction (jurisdiction_name, jurisdiction_type, state_fips, division_code)
SELECT DISTINCT
       state_name,
       CASE WHEN state_name = 'District of Columbia' THEN 'district'
            WHEN state_name = 'Puerto Rico'          THEN 'territory'
            ELSE 'state' END,
       state_fips,
       NULLIF(division_code, 'X')::smallint
FROM staging.state_population;

-- NNDSS reports New York City separately from the rest of New York State.
INSERT INTO ops.jurisdiction (jurisdiction_name, jurisdiction_type, state_fips, division_code, parent_id)
SELECT 'New York City', 'city', '36', 2, jurisdiction_id
FROM ops.jurisdiction WHERE jurisdiction_name = 'New York';

INSERT INTO ops.jurisdiction_alias
SELECT upper(jurisdiction_name), jurisdiction_id FROM ops.jurisdiction;

INSERT INTO ops.jurisdiction_alias
SELECT a.alias, j.jurisdiction_id
FROM (VALUES ('NON-US RESIDENTS',                         'Non-U.S. Residents'),
             ('COMMONWEALTH OF NORTHERN MARIANA ISLANDS', 'Northern Mariana Islands')) a(alias, name)
JOIN ops.jurisdiction j ON j.jurisdiction_name = a.name;

INSERT INTO ops.jurisdiction_population
SELECT j.jurisdiction_id, p.year::smallint, p.population::int
FROM staging.state_population p
JOIN ops.jurisdiction j ON j.state_fips = p.state_fips AND j.jurisdiction_type <> 'city';

-- ---------- MMWR calendar ------------------------------------------
-- Week 1 is the first Sunday-Saturday week containing at least four days
-- of the new year, i.e. the week containing 4 January.
WITH starts AS (
    SELECT y AS mmwr_year,
           make_date(y, 1, 4) - extract(dow FROM make_date(y, 1, 4))::int AS week1_start
    FROM generate_series(2022, 2026) y
), spans AS (
    SELECT mmwr_year, week1_start,
           (lead(week1_start) OVER (ORDER BY mmwr_year) - week1_start) / 7 AS n_weeks
    FROM starts
)
INSERT INTO ops.mmwr_week
SELECT mmwr_year, w, week1_start + (w - 1) * 7, week1_start + (w - 1) * 7 + 6
FROM spans, generate_series(1, n_weeks) w
WHERE n_weeks IS NOT NULL;

-- ---------- diseases -----------------------------------------------
INSERT INTO ops.disease (nndss_label, condition_name, case_status, category_id)
SELECT label,
       regexp_replace(label, ',\s*(Confirmed|Probable|Total)$', ''),
       substring(label FROM ',\s*(Confirmed|Probable|Total)$'),
       (SELECT category_id FROM ops.disease_category WHERE category_name = CASE
            WHEN label ~* 'chlamydia|gonorrhea|syphilis|chancroid'                          THEN 'Sexually transmitted'
            WHEN label ~* 'hepatitis'                                                       THEN 'Viral hepatitis'
            WHEN label ~* 'anthrax|smallpox|hemorrhagic|melioidosis|severe acute respiratory|plague|yellow fever'
                                                                                            THEN 'Rare / bioterrorism'
            WHEN label ~* 'campylobact|salmonell|shigell|giardi|cryptospor|shiga toxin|uremic|cyclospor|vibrio|listeri|cholera|botulism|trichinell'
                                                                                            THEN 'Enteric / foodborne'
            WHEN label ~* 'pertussis|varicella|measles|mumps|rubella|tetanus|polio|haemophilus|meningococcal|pneumococcal|diphtheria|influenza'
                                                                                            THEN 'Vaccine-preventable'
            WHEN label ~* 'ehrlichi|anaplasm|babesi|arboviral|dengue|malaria|zika|chikungunya|lyme|spotted|tularemia|rabies|q fever|brucell|leptospir|psittac|hantavirus'
                                                                                            THEN 'Vector-borne & zoonotic'
            WHEN label ~* 'coccidioid|candida'                                              THEN 'Fungal'
            WHEN label ~* 'carbapenem|vancomycin'                                           THEN 'Antimicrobial resistance'
            WHEN label ~* 'streptococcal|toxic shock|cronobacter'                           THEN 'Invasive bacterial'
            ELSE 'Respiratory & other' END)
FROM (SELECT DISTINCT trim(label) AS label FROM staging.nndss_weekly) l;

UPDATE ops.disease d
SET trend_condition = m.condition
FROM (VALUES
    ('Chlamydia trachomatis infection',                     'Chlamydia'),
    ('Gonorrhea',                                           'Gonorrhea'),
    ('Syphilis, Primary and secondary',                     'Syphilis (primary & secondary)'),
    ('Campylobacteriosis',                                  'Campylobacteriosis'),
    ('Salmonellosis (excluding Salmonella Typhi infection and Salmonella Paratyphi infection)', 'Salmonellosis'),
    ('Shigellosis',                                         'Shigellosis'),
    ('Shiga toxin-producing Escherichia coli (STEC)',       'STEC (E. coli)'),
    ('Giardiasis',                                          'Giardiasis'),
    ('Cryptosporidiosis',                                   'Cryptosporidiosis'),
    ('Cyclosporiasis',                                      'Cyclosporiasis'),
    ('Legionellosis',                                       'Legionellosis'),
    ('Pertussis',                                           'Pertussis'),
    ('Tuberculosis',                                        'Tuberculosis'),
    ('Invasive pneumococcal disease, all ages, Confirmed',  'Invasive pneumococcal disease'),
    ('Haemophilus influenzae, invasive disease, All ages, all serotypes', 'H. influenzae (invasive)'),
    ('Meningococcal disease, All serogroups',               'Meningococcal disease'),
    ('Malaria',                                             'Malaria'),
    ('Arboviral diseases, West Nile virus disease',         'West Nile virus'),
    ('Measles, Indigenous',                                 'Measles'),
    ('Measles, Imported',                                   'Measles'),
    ('Mumps',                                               'Mumps'),
    ('Dengue virus infections, Dengue',                     'Dengue'),
    ('Streptococcal toxic shock syndrome',                  'Streptococcal toxic shock'),
    ('Tularemia',                                           'Tularemia')
) m(label, condition)
WHERE d.nndss_label = m.label;

-- ---------- weekly facts -------------------------------------------
INSERT INTO ops.etl_batch (source, rows_staged)
SELECT 'CDC NNDSS x9gk-5huc', count(*) FROM staging.nndss_weekly;

WITH clean AS (
    SELECT a.jurisdiction_id,
           d.disease_id,
           s.year::smallint AS mmwr_year,
           s.week::smallint AS mmwr_week,
           CASE WHEN s.m1 ~ '^\d+(\.0+)?$' THEN round(s.m1::numeric)::int
                WHEN s.m1_flag = '-'          THEN 0
           END AS case_count,
           NULLIF(trim(s.m1_flag), '') AS flag_code
    FROM staging.nndss_weekly s
    JOIN ops.jurisdiction_alias a ON a.alias = upper(trim(s.states))   -- drops regional / national aggregate rows
    JOIN ops.disease d            ON d.nndss_label = trim(s.label)
)
INSERT INTO ops.weekly_case_report
SELECT c.*, (SELECT max(batch_id) FROM ops.etl_batch)
FROM clean c;

UPDATE ops.etl_batch b
SET rows_loaded   = (SELECT count(*) FROM ops.weekly_case_report WHERE batch_id = b.batch_id),
    rows_rejected = rows_staged - (SELECT count(*) FROM ops.weekly_case_report WHERE batch_id = b.batch_id)
WHERE batch_id = (SELECT max(batch_id) FROM ops.etl_batch);

-- ---------- validation ---------------------------------------------
-- 1. Every rejected row should be an aggregate (US total, census region, territories total).
SELECT upper(trim(states)) AS unmapped_reporting_area, count(*) AS rows
FROM staging.nndss_weekly s
WHERE NOT EXISTS (SELECT 1 FROM ops.jurisdiction_alias a WHERE a.alias = upper(trim(s.states)))
GROUP BY 1 ORDER BY 1;

-- 2. Reconcile: our jurisdiction totals vs CDC's own "U.S. Residents" row.
WITH ours AS (
    SELECT r.mmwr_year, sum(r.case_count) AS cases
    FROM ops.weekly_case_report r
    JOIN ops.jurisdiction j USING (jurisdiction_id)
    WHERE j.jurisdiction_type IN ('state', 'district', 'city')
    GROUP BY 1
), cdc AS (
    SELECT year::smallint AS mmwr_year,
           sum(CASE WHEN m1 ~ '^\d+(\.0+)?$' THEN round(m1::numeric) ELSE 0 END) AS cases
    FROM staging.nndss_weekly
    WHERE upper(trim(states)) IN ('US RESIDENTS', 'U.S. RESIDENTS')
    GROUP BY 1
)
SELECT mmwr_year, ours.cases AS summed_from_jurisdictions, cdc.cases AS cdc_us_residents_row,
       round(100.0 * (ours.cases - cdc.cases) / NULLIF(cdc.cases, 0), 2) AS pct_diff
FROM ours JOIN cdc USING (mmwr_year) ORDER BY 1;

SELECT * FROM ops.etl_batch;
