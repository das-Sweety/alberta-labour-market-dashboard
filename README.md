# Alberta Labour Market Analysis

A SQL data layer (and dashboard) built on real Statistics Canada and Government of Alberta data to answer four questions:

1. How have employment and unemployment trended in **Calgary vs. Edmonton**?
2. Which **sectors and occupations** have grown fastest in Alberta?
3. How do **wages** compare across occupations and industries (Alberta vs. Canada)?
4. Where is the labour market **tight (shortage signals)** and where is it **slack (surplus signals)**?

I started this to research which sectors to target in my own job search, then turned the analysis into a reusable reporting tool.

## Data sources (all public, Open Government Licence)

| Table | Source | Grain | Used for |
|---|---|---|---|
| 14-10-0459-01 | Statistics Canada, Labour Force Survey | monthly, 2011–Nov 2026, by CMA | Calgary vs Edmonton trends |
| 14-10-0023-01 | Statistics Canada, LFS | annual, 2001–2025, by industry | sector job growth |
| 14-10-0204-01 | Statistics Canada, SEPH | annual, 2001–2025, by industry | weekly earnings |
| 14-10-0421-01 | Statistics Canada, LFS | monthly, 2015–Nov 2026, by occupation | occupation job growth |
| 14-10-0426-01 | Statistics Canada, LFS | monthly, 2015–Nov 2026, by occupation | wages by occupation |
| 14-10-0398-01 | Statistics Canada, Job Vacancy and Wage Survey | quarterly, 2015–Q3 2026, by economic region | vacancy rate by region |
| 14-10-0326-01 | Statistics Canada, JVWS | quarterly, 2015–Q3 2023, by industry | vacancy rate by industry |
| Occupational Outlook 2023–2033 | Government of Alberta (Calgary and Edmonton regions) | annual forecast, 3-digit NOC | forward-looking demand |

Alberta and Canada (as a benchmark) are kept for every table; Calgary and Edmonton for city-level ones.

## Dashboard

![Page 1: Calgary vs Edmonton and sector growth](dashboard_page1.png)
![Page 2: Wages, vacancies and outlook](dashboard_page2.png)

The Power BI report is `Alberta-Labour-Market-Dashboard.pbix`.

## Repository contents

- `alberta-labour-market-dashboard/` contains the project files: `sql/` (schemas, load scripts and the 9 portfolio queries), `data/clean/` (13 tidy tables), `db/` (SQLite database), `scripts/` (Python cleaning and loading scripts) and `docs/` (Power BI guide, talking points).
- `Alberta-Labour-Market-Dashboard.pbix` is the Power BI report.

## Key findings

- Calgary's unemployment rate ran above Edmonton's in 2016 to 2018; from 2019 the two moved almost together.
- Professional/technical services (+45%), public administration (+42%) and finance/real estate (+35%) grew fastest from 2015 to 2025. Agriculture (-38%) shrank the most.
- Mining, oil and gas has the highest weekly earnings ($2,647 in Alberta vs $2,488 across Canada in 2025).
- In 2023, construction, transportation and warehousing, and other services show the clearest shortage signals (high vacancies, low unemployment).
- Applied sciences, education and health occupations add the most jobs in Calgary and Edmonton to 2033.

## Database design

A star schema: 5 dimensions (`dim_date`, `dim_geo`, `dim_industry`, `dim_occupation`, `dim_noc3`) and 8 fact tables, all with primary and foreign keys.

- `dim_industry` is shared by three sources, so industries join across the Labour Force, earnings and vacancy surveys on a common NAICS code.
- `dim_occupation` is a self-referencing hierarchy (`parent_key`), built from the StatCan metadata.
- `dim_industry.lfs_top_level` flags the 16 mutually exclusive industry groups, so rankings never double count a sector and its sub-groups. They add up to the all-industry total (2,590.3 vs 2,590.1 thousand in 2025).

```
dim_date ─┬─ fact_cma_labour          dim_geo ─┬─ (all facts)
          ├─ fact_vacancy_region      dim_industry ─┬─ fact_industry_employment
          ├─ fact_vacancy_industry                  ├─ fact_weekly_earnings
          ├─ fact_occupation_employment             └─ fact_vacancy_industry
          └─ fact_occupation_wages    dim_occupation ─ fact_occupation_employment / _wages
                                      dim_noc3 ─ fact_outlook
```

## How to reproduce

```bash
python3 scripts/01_clean_data.py <raw_dir> data/clean      # raw StatCan files -> tidy CSVs
python3 scripts/02_build_db.py .                           # schemas + SQLite database
python3 scripts/run_queries.py . 12                        # run the nine portfolio queries
```

- **SQL Server / Azure SQL:** run `sql/02_schema_sqlserver.sql`, then load the CSVs in `data/clean` (`sql/03_load_sqlserver.sql` for SQL Server; the Import Flat File wizard works for Azure SQL).
- **No database server:** open `db/alberta_labour.sqlite` in DB Browser for SQLite, or read the CSVs in `data/clean` directly.
- The queries in `sql/04_portfolio_queries.sql` are written in portable SQL and tested on SQLite. They were not run on SQL Server.

## The nine queries

| # | Question | Techniques |
|---|---|---|
| Q1 | Calgary vs Edmonton annual averages and YoY growth | CTE, joins, `LAG()` |
| Q2 | Monthly unemployment gap with 12-month rolling average | conditional aggregation, window frame |
| Q3 | Alberta sector job growth 2015→2025 | `RANK()`, dimension flag |
| Q4 | Alberta occupation growth 2019→2025 | annual averages from monthly data, hierarchy |
| Q5 | Alberta vs Canada hourly wage by occupation | self-join across geographies, `NULLIF` |
| Q6 | Weekly earnings by industry, Alberta vs Canada | percent change, level filtering |
| Q7 | Vacancy rate and unemployed-per-vacancy, Calgary vs Edmonton | joining monthly and quarterly facts |
| Q8 | Industry tightness scorecard (shortage vs surplus signal) | cross-survey join, `CASE` |
| Q9 | Fastest-growing occupations to 2033, Calgary vs Edmonton | `ROW_NUMBER() PARTITION BY` |

## Selected findings (from the data, as of the November 2026 release)

- In November 2026 Calgary and Edmonton both have a 3-month-average unemployment rate of 6.9%. Calgary's employment (1,055.1k) is about 20% above Edmonton's (880.4k).
- Fastest-growing Alberta sectors 2015→2025: professional, scientific and technical services (+44.9%), public administration (+41.6%), finance/insurance/real estate (+34.7%). Oil and gas and related industries lost 7.8%.
- Fastest-growing occupation groups 2019→2025: natural and applied sciences (+34.9%) and management (+27.5%).
- Health occupations have the lowest 2025 unemployment rate of the broad groups (1.3%); natural resources and agriculture has the highest (8.4%).
- Alberta pays a premium over the Canadian average in resource and trades-related occupations (e.g. +19.5% in natural resources/agriculture, +20.4% in manufacturing and utilities) and a discount in arts, culture and sport (-8.3%).
- The 2023–2033 outlook has the largest job gains in Calgary and Edmonton in applied sciences, education, and health-support occupations.

## Limitations (read before quoting a number)

- The city series are **three-month moving averages**, seasonally adjusted, so turning points are smoothed.
- Occupation employment and wages are **unadjusted monthly** series, so the queries use annual averages. 2026 covers January–November only.
- Vacancies by industry end in **Q3 2023** (StatCan stopped updating that table), so the industry tightness scorecard (Q8) is a historical snapshot. Only industries defined identically in both surveys can be joined (13 sectors).
- The Occupational Outlook files contain **employment forecasts, not shortage or surplus figures**. "Tight" and "slack" here are indicators built from vacancy and unemployment rates, not official shortage estimates.
- Q7 compares economic-region vacancies with CMA unemployment, which are different geographies; read it as a trend.
- Wages by region within Alberta (Calgary vs Edmonton) are not in these sources; wages are compared Alberta vs Canada.
- Wage and earnings data are in current (nominal) dollars, not adjusted for inflation.
