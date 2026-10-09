# Disease Surveillance Data Warehouse (PostgreSQL)

**A PostgreSQL warehouse that cleans 1.68 million rows of CDC weekly disease reports, reconciles them to CDC's national totals, and surfaces seasonal and emerging disease patterns.**

`PostgreSQL` · `SQL (CTEs, window functions, views)` · `dimensional modeling` · `ETL` · `Python (pandas, matplotlib)` · `Jupyter`

![Seasonal index heatmap](images/seasonal-heatmap.png)

## Business question

A state health department wants to know **when to staff up** for which diseases, and **which conditions are rising**. The CDC publishes weekly case counts for 120+ notifiable diseases, but the raw table mixes states with regional and national roll-ups, renames diseases between years, and uses inconsistent spellings — it can't be analyzed as-is.

## Key findings (MMWR years 2022–2025)

| | Finding |
|---|---|
| **Summer is the enteric season** | Salmonellosis, STEC (E. coli), cryptosporidiosis and campylobacteriosis all peak in **July–August** at 1.4–1.9× an average month. Cyclosporiasis is the most seasonal: its July peak is **~5×** an average month. |
| **Mosquito season is sharp and late** | West Nile virus cases in **September** are **5.1×** an average month and almost zero from December to May. |
| **Winter belongs to invasive respiratory bacteria** | Invasive pneumococcal disease and *H. influenzae* peak in **January**; pneumococcal cases are ~3× higher in winter than in summer. |
| **Pertussis resurged** | Weekly reported whooping-cough cases rose **13×** from 2022 (862) to 2024 (11,143). The 2024 rate was highest in Alaska (43.6 per 100k) and Nebraska (17.9), against 3.3 nationally. |
| **Measles returned** | 676 cases in 2025, more than the previous three years combined (82), concentrated in a spring outbreak. |

**So what?** Food-safety inspections and outbreak-investigation capacity should be planned for July–September, and vaccination messaging for pertussis and measles needs renewed priority.

![Pertussis and measles](images/pertussis-measles.png)

## Data model

Three layers in one database:

| Schema | Purpose | Tables |
|---|---|---|
| `staging` | Raw extracts loaded as text, untouched | `nndss_weekly`, `state_population` |
| `ops` | Normalized (3NF) operational model with constraints, aliases and an ETL audit log | 11 tables |
| `dw` | Star schema for analytics + reporting views | `fact_weekly_cases` + 3 dimensions, 6 views |

```mermaid
erDiagram
    census_region ||--o{ census_division : contains
    census_division ||--o{ jurisdiction : groups
    jurisdiction ||--o{ jurisdiction : "parent (NYC -> NY)"
    jurisdiction ||--o{ jurisdiction_alias : "spelled as"
    jurisdiction ||--o{ jurisdiction_population : has
    disease_category ||--o{ disease : classifies
    jurisdiction ||--o{ weekly_case_report : reports
    disease ||--o{ weekly_case_report : "counted in"
    mmwr_week ||--o{ weekly_case_report : "during"
    report_flag ||--o{ weekly_case_report : qualifies
    etl_batch ||--o{ weekly_case_report : loaded_by
```

```mermaid
erDiagram
    dim_date ||--o{ fact_weekly_cases : ""
    dim_location ||--o{ fact_weekly_cases : ""
    dim_disease ||--o{ fact_weekly_cases : ""
    fact_weekly_cases {
        int date_key FK
        int location_key FK
        int disease_key FK
        int case_count
        bool is_reported
    }
    dim_date { int date_key PK
        smallint mmwr_year
        smallint mmwr_week
        text month_name
        text season }
    dim_location { int location_key PK
        text jurisdiction_name
        text state_name
        text division_name
        text region_name }
    dim_disease { int disease_key PK
        text condition_name
        text case_status
        text category_name
        text trend_condition }
```

## Data cleaning decisions

The raw CDC table needed real cleaning work before it could be trusted:

- **Mixed grain.** Rows for states sit next to census regions, territories totals and "U.S. Residents". Only real reporting jurisdictions are loaded; the aggregates are used to **validate** the load (below).
- **Inconsistent spellings.** "US RESIDENTS" vs "U.S. RESIDENTS", "Non-US" vs "Non-U.S.", Title Case in 2025 vs UPPER CASE before. An `ops.jurisdiction_alias` table maps every spelling to one jurisdiction.
- **NYC reports separately** from the rest of New York State. It's its own jurisdiction with a parent link, and rolls up to New York for per-capita rates.
- **Flags, not zeros.** `-` means "no cases" (→ 0), `N` "not reportable" and `U` "unavailable" (→ NULL, so they don't drag averages down).
- **Disease labels change between years.** E.g. "Hepatitis, A, acute" became "Hepatitis A, Confirmed", and both appear in 2023, while Coccidioidomycosis gained Confirmed/Probable/Total splits. Summing all labels double-counts, so a curated `trend_condition` column marks the 24 labels that form consistent 2022–2025 series.
- **MMWR calendar** generated in SQL (week 1 = the Sunday–Saturday week containing 4 January), so weeks map to real dates and months.

## Validation

Summing the loaded jurisdictions reproduces CDC's own "U.S. Residents" total **exactly** in every year:

| MMWR year | Summed from jurisdictions | CDC U.S. Residents row | Difference |
|---|---|---|---|
| 2022 | 916,148 | 916,148 | 0.00% |
| 2023 | 1,089,930 | 1,089,930 | 0.00% |
| 2024 | 1,211,893 | 1,211,893 | 0.00% |
| 2025 | 1,170,676 | 1,170,676 | 0.00% |

The build also lists every unmapped reporting area (all 14 are aggregates) and logs staged/loaded/rejected row counts in `ops.etl_batch`.

## Example query

Seasonal index: each month's share of the year's cases, averaged over four years ([`sql/06_views.sql`](sql/06_views.sql)):

```sql
WITH monthly AS (
    SELECT trend_condition, mmwr_year, month_num, sum(cases) AS cases
    FROM dw.v_condition_weekly
    GROUP BY 1, 2, 3
), shares AS (
    SELECT *, cases::numeric
              / NULLIF(sum(cases) OVER (PARTITION BY trend_condition, mmwr_year), 0) AS share
    FROM monthly
)
SELECT trend_condition, month_num, round(avg(share) * 12, 2) AS seasonal_index
FROM shares
GROUP BY 1, 2;
```

## Run it

Requires PostgreSQL 13+ and Python 3.10+.

```bash
createdb surveillance
python3 scripts/01_extract.py        # downloads ~140 MB from data.cdc.gov
./scripts/build.sh                   # runs sql/01 ... sql/06 (~1 minute)

pip install -r requirements.txt
jupyter notebook analysis/seasonal_patterns.ipynb
```

## Repository structure

```
├── sql/
│   ├── 01_schema.sql            # staging, ops (3NF) and dw (star) schemas
│   ├── 02_reference_data.sql    # census regions/divisions, flags, categories, territories
│   ├── 03_load_staging.sql      # \copy raw CSVs
│   ├── 04_transform.sql         # cleaning, conforming, validation checks
│   ├── 05_warehouse.sql         # load dimensions and fact table
│   └── 06_views.sql             # reporting views (seasonality, trends, incidence, completeness)
├── scripts/                     # extract + build
├── data/reference/              # Census state population estimates 2022–2025
├── analysis/seasonal_patterns.ipynb
└── images/
```

## Limitations

- Counts are **weekly provisional** NNDSS data as published each week, which are lower than CDC's finalized annual totals. Some year-over-year growth reflects improved electronic reporting, not only more disease. Seasonal shares, which compare months within a year, are less sensitive to this.
- Weeks are assigned to a month by their Wednesday; cases are by report week, not onset date.
- Lyme disease and COVID-19 are not in this weekly table.

## Sources

- CDC, [NNDSS Weekly Data](https://data.cdc.gov/NNDSS/NNDSS-Weekly-Data/x9gk-5huc) (data.cdc.gov `x9gk-5huc`)
- U.S. Census Bureau, [Vintage 2025 state population estimates](https://www.census.gov/programs-surveys/popest.html)

---
*Tapiwa Mutarimanja · M.S. Data Analytics & Visualization, Yeshiva University*
