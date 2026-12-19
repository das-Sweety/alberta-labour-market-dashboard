/* =====================================================================================
   Alberta Labour Market -- portfolio queries
   Written in portable SQL: runs unchanged on SQL Server / Azure SQL and on SQLite.
   (No LIMIT/TOP: "top N" is done with ROW_NUMBER so both engines accept it.)
   Every query answers one of the four dashboard questions; the comment above each says which.
   ===================================================================================== */


/* -------------------------------------------------------------------------------------
   Q1  [Calgary vs Edmonton]  Annual averages and year-over-year employment growth
   Concepts: JOIN across fact + 2 dimensions, GROUP BY, LAG() window function.
   Note: source is a seasonally adjusted 3-month moving average; 2026 covers Jan-Nov only.
   ------------------------------------------------------------------------------------- */
WITH annual AS (
    SELECT d.year,
           g.geo_name,
           AVG(f.employment_k)        AS employment_k,
           AVG(f.unemployment_rate)   AS unemployment_rate,
           AVG(f.participation_rate)  AS participation_rate
    FROM fact_cma_labour f
    JOIN dim_date d ON d.date_key = f.date_key
    JOIN dim_geo  g ON g.geo_id   = f.geo_id
    WHERE g.geo_type = 'CMA'
    GROUP BY d.year, g.geo_name
)
SELECT year,
       geo_name,
       ROUND(employment_k, 1)       AS employment_thousands,
       ROUND(100.0 * (employment_k - LAG(employment_k) OVER (PARTITION BY geo_name ORDER BY year))
                   / LAG(employment_k) OVER (PARTITION BY geo_name ORDER BY year), 1) AS employment_yoy_pct,
       ROUND(unemployment_rate, 1)  AS unemployment_rate,
       ROUND(participation_rate, 1) AS participation_rate
FROM annual
WHERE year >= 2015
ORDER BY geo_name, year;


/* -------------------------------------------------------------------------------------
   Q2  [Calgary vs Edmonton]  Monthly unemployment-rate gap with a 12-month rolling average
   Concepts: conditional aggregation (pivot), rolling window frame, filtering AFTER the window.
   Positive gap = Calgary's unemployment rate is higher than Edmonton's.
   ------------------------------------------------------------------------------------- */
WITH pivoted AS (
    SELECT f.date_key,
           MAX(CASE WHEN g.geo_name = 'Calgary'  THEN f.unemployment_rate END) AS calgary,
           MAX(CASE WHEN g.geo_name = 'Edmonton' THEN f.unemployment_rate END) AS edmonton
    FROM fact_cma_labour f
    JOIN dim_geo g ON g.geo_id = f.geo_id
    WHERE g.geo_type = 'CMA'
    GROUP BY f.date_key
),
with_roll AS (
    SELECT date_key, calgary, edmonton,
           calgary - edmonton AS gap_pts,
           AVG(calgary - edmonton) OVER (ORDER BY date_key ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS gap_12m_avg
    FROM pivoted
)
SELECT d.year_month, r.calgary, r.edmonton,
       ROUND(r.gap_pts, 1)    AS gap_pts,
       ROUND(r.gap_12m_avg, 2) AS gap_12m_avg
FROM with_roll r
JOIN dim_date d ON d.date_key = r.date_key
WHERE d.year >= 2019
ORDER BY r.date_key;


/* -------------------------------------------------------------------------------------
   Q3  [Sector job growth]  Alberta employment growth by industry, 2015 -> 2025
   Concepts: conditional aggregation, RANK(), dimension flag (lfs_top_level) to avoid double counting.
   Only the 16 mutually exclusive top-level industry groups are ranked.
   ------------------------------------------------------------------------------------- */
WITH base AS (
    SELECT i.industry_name,
           MAX(CASE WHEN e.year = 2015 THEN e.employment_k END) AS emp_2015,
           MAX(CASE WHEN e.year = 2019 THEN e.employment_k END) AS emp_2019,
           MAX(CASE WHEN e.year = 2025 THEN e.employment_k END) AS emp_2025
    FROM fact_industry_employment e
    JOIN dim_industry i ON i.industry_key = e.industry_key
    JOIN dim_geo g      ON g.geo_id = e.geo_id
    WHERE g.geo_name = 'Alberta' AND i.lfs_top_level = 1
    GROUP BY i.industry_name
)
SELECT RANK() OVER (ORDER BY 100.0 * (emp_2025 - emp_2015) / emp_2015 DESC) AS growth_rank,
       industry_name,
       emp_2015, emp_2025,
       ROUND(emp_2025 - emp_2015, 1)                      AS jobs_added_thousands,
       ROUND(100.0 * (emp_2025 - emp_2015) / emp_2015, 1) AS growth_pct_2015_2025,
       ROUND(100.0 * (emp_2025 - emp_2019) / emp_2019, 1) AS growth_pct_2019_2025
FROM base
ORDER BY growth_rank;


/* -------------------------------------------------------------------------------------
   Q4  [Occupation job growth]  Alberta employment by broad occupation group, 2019 -> 2025
   Concepts: AVG over monthly data to get annual averages (the source series is unadjusted),
             self-referencing dimension (parent_key) to pick the 10 top-level groups.
   ------------------------------------------------------------------------------------- */
WITH annual AS (
    SELECT o.noc_name, d.year,
           AVG(f.employment_k)      AS employment_k,
           AVG(f.unemployment_rate) AS unemployment_rate
    FROM fact_occupation_employment f
    JOIN dim_occupation o ON o.occupation_key = f.occupation_key
    JOIN dim_date d       ON d.date_key = f.date_key
    JOIN dim_geo g        ON g.geo_id = f.geo_id
    WHERE g.geo_name = 'Alberta' AND o.level = 1 AND o.noc_code <> 'UNCLASSIFIED'
    GROUP BY o.noc_name, d.year
)
SELECT a25.noc_name AS occupation_group,
       ROUND(a19.employment_k, 1) AS emp_2019_k,
       ROUND(a25.employment_k, 1) AS emp_2025_k,
       ROUND(a25.employment_k - a19.employment_k, 1)                        AS jobs_added_k,
       ROUND(100.0 * (a25.employment_k - a19.employment_k) / a19.employment_k, 1) AS growth_pct,
       ROUND(a25.unemployment_rate, 1) AS unemployment_rate_2025
FROM annual a25
JOIN annual a19 ON a19.noc_name = a25.noc_name AND a19.year = 2019
WHERE a25.year = 2025
ORDER BY growth_pct DESC;


/* -------------------------------------------------------------------------------------
   Q5  [Wages by occupation]  Alberta vs Canada average hourly wage by broad occupation, 2025
   Concepts: self-join of the same fact on geography, CASE/NULLIF-safe ratio, 5-year wage growth.
   ------------------------------------------------------------------------------------- */
WITH wages AS (
    SELECT o.noc_name, d.year, g.geo_name, AVG(f.avg_hourly_wage) AS wage
    FROM fact_occupation_wages f
    JOIN dim_occupation o ON o.occupation_key = f.occupation_key
    JOIN dim_date d       ON d.date_key = f.date_key
    JOIN dim_geo g        ON g.geo_id = f.geo_id
    WHERE f.type_of_work = 'Both full- and part-time employees'
      AND (o.level = 1 OR o.noc_code = '00-95')
      AND d.year IN (2020, 2025)
    GROUP BY o.noc_name, d.year, g.geo_name
)
SELECT ab.noc_name AS occupation_group,
       ROUND(ab.wage, 2)  AS alberta_hourly_2025,
       ROUND(ca.wage, 2)  AS canada_hourly_2025,
       ROUND(100.0 * (ab.wage - ca.wage) / NULLIF(ca.wage, 0), 1)       AS alberta_premium_pct,
       ROUND(100.0 * (ab.wage - ab20.wage) / NULLIF(ab20.wage, 0), 1)   AS alberta_wage_growth_pct_2020_2025
FROM wages ab
JOIN wages ca   ON ca.noc_name = ab.noc_name AND ca.year = ab.year AND ca.geo_name = 'Canada'
JOIN wages ab20 ON ab20.noc_name = ab.noc_name AND ab20.year = 2020 AND ab20.geo_name = 'Alberta'
WHERE ab.geo_name = 'Alberta' AND ab.year = 2025
ORDER BY alberta_hourly_2025 DESC;


/* -------------------------------------------------------------------------------------
   Q6  [Wages by industry]  Weekly earnings by industry sector: Alberta vs Canada, 2015 and 2025
   Concepts: JOIN on two geographies, percent change, filtering a hierarchy to one level.
   ------------------------------------------------------------------------------------- */
WITH e AS (
    SELECT i.industry_name, f.year, g.geo_name, f.avg_weekly_earnings AS wk
    FROM fact_weekly_earnings f
    JOIN dim_industry i ON i.industry_key = f.industry_key
    JOIN dim_geo g      ON g.geo_id = f.geo_id
    WHERE i.level IN ('Sector', 'Total') AND f.year IN (2015, 2025)
)
SELECT ab.industry_name,
       ab.wk                                                         AS alberta_weekly_2025,
       ca.wk                                                         AS canada_weekly_2025,
       ROUND(100.0 * (ab.wk - ca.wk) / ca.wk, 1)                     AS alberta_premium_pct,
       ROUND(100.0 * (ab.wk - ab15.wk) / ab15.wk, 1)                 AS alberta_growth_pct_2015_2025
FROM e ab
JOIN e ca   ON ca.industry_name = ab.industry_name AND ca.year = ab.year AND ca.geo_name = 'Canada'
JOIN e ab15 ON ab15.industry_name = ab.industry_name AND ab15.year = 2015 AND ab15.geo_name = 'Alberta'
WHERE ab.geo_name = 'Alberta' AND ab.year = 2025
  AND ab.wk IS NOT NULL AND ca.wk IS NOT NULL AND ab15.wk IS NOT NULL
ORDER BY ab.wk DESC;


/* -------------------------------------------------------------------------------------
   Q7  [Shortage vs surplus: regions]  Vacancy rate and "unemployed people per job vacancy"
       Calgary vs Edmonton, by quarter
   Concepts: joining facts at different grains (monthly CMA -> quarterly region) via dim_date.
   Caveat: vacancies are for the economic region, unemployment for the (smaller) CMA -- an
           approximation, so read the ratio as a trend, not an exact count.
           The vacancy source has no values for 2020 Q2 and Q3, so those quarters are absent.
   ------------------------------------------------------------------------------------- */
WITH unemp_q AS (
    SELECT d.year, d.quarter, g.geo_name, AVG(f.unemployment_k) AS unemployed_k
    FROM fact_cma_labour f
    JOIN dim_date d ON d.date_key = f.date_key
    JOIN dim_geo  g ON g.geo_id = f.geo_id
    WHERE g.geo_type = 'CMA'
    GROUP BY d.year, d.quarter, g.geo_name
),
vac_q AS (
    SELECT d.year, d.quarter, g.geo_name, v.job_vacancies, v.job_vacancy_rate
    FROM fact_vacancy_region v
    JOIN dim_date d ON d.date_key = v.date_key
    JOIN dim_geo  g ON g.geo_id = v.geo_id
    WHERE g.geo_type = 'Economic region' AND g.geo_name IN ('Calgary', 'Edmonton')
)
SELECT vq.year, vq.quarter, vq.geo_name,
       vq.job_vacancy_rate,
       ROUND(uq.unemployed_k, 1) AS unemployed_thousands,
       vq.job_vacancies,
       ROUND(1000.0 * uq.unemployed_k / NULLIF(vq.job_vacancies, 0), 1) AS unemployed_per_vacancy
FROM vac_q vq
JOIN unemp_q uq ON uq.year = vq.year AND uq.quarter = vq.quarter AND uq.geo_name = vq.geo_name
WHERE vq.year >= 2019
ORDER BY vq.geo_name, vq.year, vq.quarter;


/* -------------------------------------------------------------------------------------
   Q8  [Shortage vs surplus: industries]  Labour-market tightness scorecard, Alberta, 2023
   Joins two different surveys (Job Vacancy and Wage Survey + Labour Force Survey) on the shared
   industry key, then labels each sector against the all-industry benchmark.
     Tight  = vacancy rate above benchmark AND unemployment rate below benchmark  (shortage signal)
     Slack  = vacancy rate below benchmark AND unemployment rate above benchmark  (surplus signal)
   Only sectors that exist in both surveys at the same level can be joined. The vacancy-by-industry
   table ends in Q3 2023, so this is a historical snapshot (4 quarters ending Q3 2023).
   ------------------------------------------------------------------------------------- */
WITH vac AS (
    SELECT v.industry_key,
           AVG(v.job_vacancy_rate)        AS vacancy_rate,
           AVG(v.avg_offered_hourly_wage) AS offered_wage
    FROM fact_vacancy_industry v
    JOIN dim_geo g ON g.geo_id = v.geo_id
    WHERE g.geo_name = 'Alberta' AND v.date_key BETWEEN 20221001 AND 20230701
    GROUP BY v.industry_key
),
lfs AS (
    SELECT e.industry_key, e.unemployment_rate, e.employment_k
    FROM fact_industry_employment e
    JOIN dim_geo g ON g.geo_id = e.geo_id
    WHERE g.geo_name = 'Alberta' AND e.year = 2023
),
bench AS (
    SELECT vac.vacancy_rate AS bench_vac, lfs.unemployment_rate AS bench_unemp
    FROM vac JOIN lfs ON lfs.industry_key = vac.industry_key
    JOIN dim_industry i ON i.industry_key = vac.industry_key
    WHERE i.naics_code = 'TOTAL'
)
SELECT i.industry_name,
       ROUND(vac.vacancy_rate, 1)      AS vacancy_rate,
       ROUND(lfs.unemployment_rate, 1) AS unemployment_rate,
       ROUND(vac.offered_wage, 2)      AS avg_offered_hourly_wage,
       lfs.employment_k,
       CASE WHEN lfs.unemployment_rate IS NULL THEN 'Insufficient data'
            WHEN vac.vacancy_rate > b.bench_vac AND lfs.unemployment_rate < b.bench_unemp THEN 'Tight (shortage signal)'
            WHEN vac.vacancy_rate < b.bench_vac AND lfs.unemployment_rate > b.bench_unemp THEN 'Slack (surplus signal)'
            ELSE 'Mixed' END AS labour_market_signal
FROM vac
JOIN lfs ON lfs.industry_key = vac.industry_key
JOIN dim_industry i ON i.industry_key = vac.industry_key
CROSS JOIN bench b
WHERE i.naics_code <> 'TOTAL'
ORDER BY vac.vacancy_rate DESC;


/* -------------------------------------------------------------------------------------
   Q9  [Forward-looking]  Occupations adding the most jobs to 2033, Calgary vs Edmonton
       (Alberta Occupational Outlook 2023-2033)
   Concepts: ROW_NUMBER() PARTITION BY for a per-region top 10, pivoted into one row per occupation.
   ------------------------------------------------------------------------------------- */
WITH r AS (
    SELECT g.geo_name, n.noc3_code, n.noc3_name,
           MAX(CASE WHEN o.year = 2023 THEN o.employment_forecast END) AS emp_2023,
           MAX(CASE WHEN o.year = 2033 THEN o.employment_forecast END) AS emp_2033
    FROM fact_outlook o
    JOIN dim_noc3 n ON n.noc3_key = o.noc3_key
    JOIN dim_geo  g ON g.geo_id = o.geo_id
    WHERE n.noc3_code <> 'TOTAL'
    GROUP BY g.geo_name, n.noc3_code, n.noc3_name
),
ranked AS (
    SELECT geo_name, noc3_code, noc3_name, emp_2023, emp_2033,
           emp_2033 - emp_2023 AS jobs_added,
           ROW_NUMBER() OVER (PARTITION BY geo_name ORDER BY emp_2033 - emp_2023 DESC) AS rn
    FROM r
    WHERE emp_2023 IS NOT NULL AND emp_2033 IS NOT NULL
)
SELECT c.noc3_code, c.noc3_name,
       c.jobs_added                                              AS calgary_jobs_added,
       ROUND(100.0 * c.jobs_added / c.emp_2023, 1)               AS calgary_growth_pct,
       e.jobs_added                                              AS edmonton_jobs_added,
       ROUND(100.0 * e.jobs_added / e.emp_2023, 1)               AS edmonton_growth_pct
FROM ranked c
LEFT JOIN ranked e ON e.noc3_code = c.noc3_code AND e.geo_name = 'Edmonton'
WHERE c.geo_name = 'Calgary' AND c.rn <= 10
ORDER BY c.jobs_added DESC;
