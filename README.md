# Disease Surveillance Database (PostgreSQL)

I built a PostgreSQL database from CDC weekly disease reports, cleaned the data, and used SQL to find when different diseases peak during the year.

**Tools:** PostgreSQL, SQL, Python (pandas, matplotlib), Jupyter

![Seasonal heatmap](images/seasonal-heatmap.png)

## Why

Health departments need to know when to prepare for different diseases and which ones are rising. The CDC publishes weekly case counts, but the raw data is messy and can't be analyzed as it is.

## What I did

1. Downloaded about 1.7 million rows of CDC weekly disease data (2022–2025).
2. Cleaned the data:
   - removed regional and national total rows so only states were left
   - fixed different spellings of the same place (for example "US RESIDENTS" and "U.S. RESIDENTS")
   - matched disease names that changed between years
   - treated "not reported" as missing instead of zero
3. Designed the database tables, including a star schema (one main fact table and three lookup tables) for analysis.
4. Checked my work: when I added up all the states, the totals matched the CDC's national totals exactly for every year.
5. Wrote SQL views to find seasonal patterns and trends.

## What I found

- **Food-related infections** (like Salmonella and E. coli) peak in **July and August**.
- **West Nile virus** peaks sharply in **September**.
- **Pneumonia-type infections** peak in **January**.
- **Whooping cough** cases rose sharply from 2022 to 2024.
- **Measles** cases in 2025 were higher than the previous three years combined.

**Suggestion:** plan food-safety inspections for summer, and make vaccination messaging for whooping cough and measles a priority.

![Pertussis and measles](images/pertussis-measles.png)

## Limitations

- These are early weekly numbers, which are lower than the CDC's final yearly totals.
- Some of the increase may come from better reporting, not only more disease.
- Lyme disease and COVID-19 are not in this dataset.

## Files

- [`sql/`](sql/): database tables, cleaning and analysis queries (run in order 01 to 06)
- [`analysis/seasonal_patterns.ipynb`](analysis/seasonal_patterns.ipynb): charts and findings
- [`scripts/`](scripts/): download data and build the database

**How to run:** create a PostgreSQL database called `surveillance`, run `scripts/01_extract.py`, then `scripts/build.sh`, then open the notebook.

**Data:** [CDC NNDSS Weekly Data](https://data.cdc.gov/NNDSS/NNDSS-Weekly-Data/x9gk-5huc) and [U.S. Census population estimates](https://www.census.gov/programs-surveys/popest.html)

---
*Class project, M.S. Data Analytics & Visualization, Yeshiva University (Spring 2025)*
