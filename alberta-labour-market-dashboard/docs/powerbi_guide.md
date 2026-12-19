# Power BI build guide

## 0. Platform note
Power BI Desktop is a Windows application. On a Mac you need one of: a Windows PC / school lab computer,
a Windows VM (Parallels, UTM), or Windows 365 / a cloud PC. The Power BI **Service** (web) runs on any
computer, so you can publish from Windows and then view/share on your Mac.
SQL Server Express is also Windows-only; use **Azure SQL Database (free offer)** from a Mac, or skip the
server and connect Power BI to the CSVs in `data/clean/` (Get Data -> Text/CSV) with the same model.

## 1. Load the data
Get Data -> SQL Server (or Text/CSV folder). Import all 13 tables (Import mode, not DirectQuery).
Hide the key columns (`*_key`, `geo_id`) from report view after the relationships are set.

## 2. Relationships (Model view)
All one-to-many, single direction, from dimension (1) to fact (*):

| Dimension | Fact tables |
|---|---|
| dim_date[date_key] | fact_cma_labour, fact_vacancy_region, fact_vacancy_industry, fact_occupation_employment, fact_occupation_wages, fact_outlook (by year) |
| dim_geo[geo_id] | every fact table |
| dim_industry[industry_key] | fact_industry_employment, fact_weekly_earnings, fact_vacancy_industry |
| dim_occupation[occupation_key] | fact_occupation_employment, fact_occupation_wages |
| dim_noc3[noc3_key] | fact_outlook |

Notes
- fact_industry_employment, fact_weekly_earnings and fact_outlook have a `year` column, not a date key.
  Relate them to a small `dim_year` table (`DimYear = DISTINCT(SELECTCOLUMNS(dim_date, "year", dim_date[year]))`)
  so one Year slicer filters everything.
- dim_occupation is self-referencing; do not create a relationship for `parent_key` (use `level` to filter).
- Mark dim_date as the date table (Table tools -> Mark as date table -> `date`).

## 3. DAX measures
```DAX
-- Labour force (Calgary vs Edmonton page)
Employment (000s)      = AVERAGE ( fact_cma_labour[employment_k] )
Unemployment Rate      = AVERAGE ( fact_cma_labour[unemployment_rate] )
Participation Rate     = AVERAGE ( fact_cma_labour[participation_rate] )
Employment YoY %       =
    VAR cur  = [Employment (000s)]
    VAR prev = CALCULATE ( [Employment (000s)], SAMEPERIODLASTYEAR ( dim_date[date] ) )
    RETURN DIVIDE ( cur - prev, prev )
Unemp Rate 12M Avg     =
    AVERAGEX ( DATESINPERIOD ( dim_date[date], MAX ( dim_date[date] ), -12, MONTH ), [Unemployment Rate] )

-- Sector / occupation growth (filter dim_industry[lfs_top_level] = 1 on the visual)
Industry Employment    = SUM ( fact_industry_employment[employment_k] )
Emp 2015               = CALCULATE ( [Industry Employment], dim_year[year] = 2015 )
Emp Latest             = CALCULATE ( [Industry Employment], dim_year[year] = MAX ( dim_year[year] ) )
Growth Since 2015 %    = DIVIDE ( [Emp Latest] - [Emp 2015], [Emp 2015] )

-- Wages
Avg Hourly Wage        = AVERAGE ( fact_occupation_wages[avg_hourly_wage] )
Avg Weekly Earnings    = AVERAGE ( fact_weekly_earnings[avg_weekly_earnings] )
Alberta Wage Premium % =
    VAR ab = CALCULATE ( [Avg Hourly Wage], dim_geo[geo_name] = "Alberta" )
    VAR ca = CALCULATE ( [Avg Hourly Wage], dim_geo[geo_name] = "Canada" )
    RETURN DIVIDE ( ab - ca, ca )

-- Tightness / slack
Job Vacancy Rate       = AVERAGE ( fact_vacancy_region[job_vacancy_rate] )
Unemployed per Vacancy = DIVIDE ( 1000 * [Unemployed (000s)], SUM ( fact_vacancy_region[job_vacancies] ) )
Unemployed (000s)      = AVERAGE ( fact_cma_labour[unemployment_k] )
Labour Signal          =
    VAR v = [Job Vacancy Rate]  VAR u = [Unemployment Rate]
    VAR bv = CALCULATE ( [Job Vacancy Rate], ALL ( dim_industry ) )
    VAR bu = CALCULATE ( [Unemployment Rate], ALL ( dim_industry ) )
    RETURN SWITCH ( TRUE (), v > bv && u < bu, "Tight", v < bv && u > bu, "Slack", "Mixed" )

-- Outlook
Jobs Added to 2033     =
    CALCULATE ( SUM ( fact_outlook[employment_forecast] ), dim_year[year] = 2033 )
  - CALCULATE ( SUM ( fact_outlook[employment_forecast] ), dim_year[year] = 2023 )
```
Check each measure against the matching SQL query result (README, Q1-Q9). If a DAX number and a SQL
number differ, find out why before publishing. That reconciliation is the best interview story.
(Check the exact column names in your loaded model; they match `sql/02_schema_sqlserver.sql`.)

## 4. Pages
**Page 1 - Calgary vs Edmonton and the sector picture**
- Slicers: Year (between), Region (dim_geo[geo_label]), Industry
- KPI cards: Employment, Unemployment Rate, Participation, Employment YoY %
- Line chart: Unemployment Rate by month, Calgary vs Edmonton (legend = geo_name, filter geo_type = CMA)
- Clustered bar: Growth Since 2015 % by industry (top-level only)
- Table: Q3-style ranking with data bars

**Page 2 - Wages and tightness**
- Slicers: Year, Occupation group (dim_occupation level 1)
- Bar: Avg Hourly Wage by occupation, Alberta vs Canada; card: Alberta Wage Premium %
- Bar: Avg Weekly Earnings by industry
- Scatter: Job Vacancy Rate (x) vs Unemployment Rate (y), one dot per industry, quadrants labelled Tight / Slack
  (2023 data; say so in the subtitle)
- Matrix: Calgary and Edmonton top-10 occupations by Jobs Added to 2033

Design: one accent colour for Alberta, grey for Canada; Calgary and Edmonton in two clearly different colours;
titles that state the finding ("Calgary's unemployment has run above Edmonton's since 2022"), not the field name.
Add a small text box on each page: "Source: Statistics Canada tables ...; Government of Alberta Occupational Outlook".

## 5. Publish
1. Home -> Publish -> choose "My workspace" (needs a free work/school email account; personal Gmail is not accepted).
2. In the Service open the report -> File -> Embed report -> **Publish to web (public)** for a public link
   (check your organisation's policy first; the data is public, but the setting may be disabled by an admin).
   If it is disabled, use Share -> link for named people, or record a 60-second screen capture instead.
3. Put the link and 2-3 screenshots in the README.
