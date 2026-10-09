-- =====================================================================
-- Disease Surveillance Data Warehouse — schema
--   staging : raw CDC / Census extracts, loaded as text
--   ops     : normalized (3NF) operational model
--   dw      : star schema for analytics
-- =====================================================================

DROP SCHEMA IF EXISTS dw CASCADE;
DROP SCHEMA IF EXISTS ops CASCADE;
DROP SCHEMA IF EXISTS staging CASCADE;
CREATE SCHEMA staging;
CREATE SCHEMA ops;
CREATE SCHEMA dw;

-- ---------------------------------------------------------------------
-- staging
-- ---------------------------------------------------------------------
CREATE TABLE staging.nndss_weekly (
    states      text,
    year        text,
    week        text,
    label       text,
    m1          text,
    m1_flag     text,
    location1   text,
    location2   text,
    sort_order  text
);

CREATE TABLE staging.state_population (
    state_fips    text,
    state_name    text,
    region_code   text,
    division_code text,
    year          text,
    population    text
);

-- ---------------------------------------------------------------------
-- ops: geography
-- ---------------------------------------------------------------------
CREATE TABLE ops.census_region (
    region_code  smallint PRIMARY KEY,
    region_name  text NOT NULL UNIQUE
);

CREATE TABLE ops.census_division (
    division_code  smallint PRIMARY KEY,
    division_name  text NOT NULL UNIQUE,
    region_code    smallint NOT NULL REFERENCES ops.census_region
);

CREATE TABLE ops.jurisdiction (
    jurisdiction_id    serial PRIMARY KEY,
    jurisdiction_name  text NOT NULL UNIQUE,
    jurisdiction_type  text NOT NULL CHECK (jurisdiction_type IN
                       ('state', 'district', 'city', 'territory', 'non_resident')),
    state_fips         char(2),
    division_code      smallint REFERENCES ops.census_division,
    -- NYC reports separately from New York State; rates roll it up to its parent.
    parent_id          int REFERENCES ops.jurisdiction
);

-- NNDSS spells the same place several ways across years ("US RESIDENTS" vs
-- "U.S. RESIDENTS", Title Case vs UPPER). Every raw spelling maps here.
CREATE TABLE ops.jurisdiction_alias (
    alias            text PRIMARY KEY,
    jurisdiction_id  int NOT NULL REFERENCES ops.jurisdiction
);

CREATE TABLE ops.jurisdiction_population (
    jurisdiction_id  int NOT NULL REFERENCES ops.jurisdiction,
    year             smallint NOT NULL,
    population       int NOT NULL CHECK (population > 0),
    PRIMARY KEY (jurisdiction_id, year)
);

-- ---------------------------------------------------------------------
-- ops: diseases
-- ---------------------------------------------------------------------
CREATE TABLE ops.disease_category (
    category_id    smallserial PRIMARY KEY,
    category_name  text NOT NULL UNIQUE,
    description    text
);

CREATE TABLE ops.disease (
    disease_id     serial PRIMARY KEY,
    nndss_label    text NOT NULL UNIQUE,
    condition_name text NOT NULL,           -- label with case-status suffix removed
    case_status    text CHECK (case_status IN ('Confirmed', 'Probable', 'Total')),
    category_id    smallint NOT NULL REFERENCES ops.disease_category,
    -- CDC renames labels and adds Confirmed/Probable splits between years, so
    -- summing every label double-counts. trend_condition names the labels that
    -- form one consistent 2022-2025 series; NULL = excluded from trend analysis.
    trend_condition text
);

-- ---------------------------------------------------------------------
-- ops: reporting calendar and facts
-- ---------------------------------------------------------------------
CREATE TABLE ops.mmwr_week (
    mmwr_year   smallint NOT NULL,
    mmwr_week   smallint NOT NULL CHECK (mmwr_week BETWEEN 1 AND 53),
    week_start  date NOT NULL UNIQUE,      -- Sunday
    week_end    date NOT NULL,             -- Saturday
    PRIMARY KEY (mmwr_year, mmwr_week)
);

CREATE TABLE ops.report_flag (
    flag_code    text PRIMARY KEY,
    description  text NOT NULL,
    implies_zero boolean NOT NULL          -- '-' means "no reported cases"
);

CREATE TABLE ops.etl_batch (
    batch_id      serial PRIMARY KEY,
    source        text NOT NULL,
    started_at    timestamptz NOT NULL DEFAULT now(),
    rows_staged   int,
    rows_loaded   int,
    rows_rejected int
);

CREATE TABLE ops.weekly_case_report (
    jurisdiction_id  int NOT NULL REFERENCES ops.jurisdiction,
    disease_id       int NOT NULL REFERENCES ops.disease,
    mmwr_year        smallint NOT NULL,
    mmwr_week        smallint NOT NULL,
    case_count       int CHECK (case_count >= 0),   -- NULL when not reportable / unavailable
    flag_code        text REFERENCES ops.report_flag,
    batch_id         int NOT NULL REFERENCES ops.etl_batch,
    PRIMARY KEY (jurisdiction_id, disease_id, mmwr_year, mmwr_week),
    FOREIGN KEY (mmwr_year, mmwr_week) REFERENCES ops.mmwr_week
);

-- ---------------------------------------------------------------------
-- dw: star schema
-- ---------------------------------------------------------------------
CREATE TABLE dw.dim_date (
    date_key      int PRIMARY KEY,         -- yyyyww
    mmwr_year     smallint NOT NULL,
    mmwr_week     smallint NOT NULL,
    week_start    date NOT NULL,
    month_num     smallint NOT NULL,       -- month of the week's Wednesday
    month_name    text NOT NULL,
    quarter       smallint NOT NULL,
    season        text NOT NULL            -- meteorological season (N. hemisphere)
);

CREATE TABLE dw.dim_location (
    location_key       int PRIMARY KEY,
    jurisdiction_name  text NOT NULL,
    jurisdiction_type  text NOT NULL,
    state_name         text,               -- NYC rolls up to New York
    division_name      text,
    region_name        text
);

CREATE TABLE dw.dim_disease (
    disease_key     int PRIMARY KEY,
    nndss_label     text NOT NULL,
    condition_name  text NOT NULL,
    case_status     text,
    category_name   text NOT NULL,
    trend_condition text
);

CREATE TABLE dw.fact_weekly_cases (
    date_key      int NOT NULL REFERENCES dw.dim_date,
    location_key  int NOT NULL REFERENCES dw.dim_location,
    disease_key   int NOT NULL REFERENCES dw.dim_disease,
    case_count    int,                     -- NULL = not reported
    is_reported   boolean NOT NULL,
    PRIMARY KEY (date_key, location_key, disease_key)
);

CREATE INDEX ON dw.fact_weekly_cases (disease_key, date_key);
CREATE INDEX ON dw.fact_weekly_cases (location_key);
