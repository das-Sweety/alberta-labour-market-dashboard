# Talking about this project

## 30 seconds
"I wanted to know which parts of Alberta's job market to target, so I pulled Statistics Canada and Government of
Alberta data into a SQL database, designed it as a star schema, and wrote nine analysis queries. I then built a
Power BI dashboard on top comparing Calgary and Edmonton, sector and occupation growth, wages, and where the market
is tight or slack. The most useful thing I found was that growth was in professional services, public
administration and health, while oil and gas related employment fell 7.8% from 2015 to 2025."

## 90 seconds (add)
- **Data work:** six StatCan tables that use different industry and occupation coding. I mapped them to one shared
  industry key and flagged the 16 mutually exclusive industry groups so sector totals add up (2,590.3 vs 2,590.1 thousand).
- **A problem I solved:** the occupation wage table is 11.65 GB. I filtered it to Alberta and Canada before loading,
  which cut it to 72 MB.
- **A limit I was honest about:** Alberta's outlook files only forecast employment; they do not publish shortage figures.
  So I built tightness and slack indicators from vacancy rate and unemployment rate and labelled them as indicators.
- **Validation:** I spot-checked results against the raw files (Alberta management employment 259.7k, mining weekly
  earnings $2,647.02, Calgary vacancy rate 2.9%) and checked foreign keys.

## Likely questions
- *Why a star schema?* One shared industry/geo/date dimension lets different surveys join; the facts stay small and fast.
- *Why LAG instead of a self-join in Q1?* Same result with one pass and clearer intent.
- *How do you avoid double counting?* `lfs_top_level` flag in dim_industry; rankings filter on it.
- *Why annual averages for occupations?* The source is monthly and not seasonally adjusted, so year-over-year
  comparisons of single months mix seasonality with trend.
- *What would you do next?* Add Calgary vs Edmonton wages by occupation (needs the Alberta ALIS site), adjust wages for inflation
  with the CPI, and refresh automatically from the StatCan API.
- *Limitations?* 3-month moving averages, vacancy-by-industry stops in Q3 2023, region vs CMA boundary mismatch in Q7.
