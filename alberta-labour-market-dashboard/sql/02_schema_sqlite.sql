-- Alberta Labour Market -- schema (SQLite, for local testing)

CREATE TABLE dim_date (
    date_key INTEGER NOT NULL,
    date TEXT,
    year INTEGER,
    month INTEGER,
    quarter INTEGER,
    year_month TEXT,
    month_name TEXT,
    CONSTRAINT pk_dim_date PRIMARY KEY (date_key)
);

CREATE TABLE dim_geo (
    geo_id INTEGER NOT NULL,
    geo_name TEXT,
    geo_type TEXT,
    province TEXT,
    geo_label TEXT,
    CONSTRAINT pk_dim_geo PRIMARY KEY (geo_id)
);

CREATE TABLE dim_industry (
    industry_key INTEGER NOT NULL,
    naics_code TEXT,
    industry_name TEXT,
    level TEXT,
    lfs_top_level INTEGER,
    CONSTRAINT pk_dim_industry PRIMARY KEY (industry_key)
);

CREATE TABLE dim_occupation (
    occupation_key INTEGER NOT NULL,
    parent_key INTEGER,
    noc_code TEXT,
    noc_name TEXT,
    level INTEGER,
    CONSTRAINT pk_dim_occupation PRIMARY KEY (occupation_key),
    CONSTRAINT fk_dim_occupation_parent_key FOREIGN KEY (parent_key) REFERENCES dim_occupation(occupation_key)
);

CREATE TABLE dim_noc3 (
    noc3_key INTEGER NOT NULL,
    noc3_code TEXT,
    noc3_name TEXT,
    CONSTRAINT pk_dim_noc3 PRIMARY KEY (noc3_key)
);

CREATE TABLE fact_cma_labour (
    date_key INTEGER NOT NULL,
    geo_id INTEGER NOT NULL,
    population_k REAL,
    labour_force_k REAL,
    employment_k REAL,
    unemployment_k REAL,
    unemployment_rate REAL,
    participation_rate REAL,
    employment_rate REAL,
    CONSTRAINT pk_fact_cma_labour PRIMARY KEY (date_key, geo_id),
    CONSTRAINT fk_fact_cma_labour_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_cma_labour_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id)
);

CREATE TABLE fact_industry_employment (
    year INTEGER NOT NULL,
    geo_id INTEGER NOT NULL,
    industry_key INTEGER NOT NULL,
    labour_force_k REAL,
    employment_k REAL,
    full_time_k REAL,
    part_time_k REAL,
    unemployment_k REAL,
    unemployment_rate REAL,
    CONSTRAINT pk_fact_industry_employment PRIMARY KEY (year, geo_id, industry_key),
    CONSTRAINT fk_fact_industry_employment_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_industry_employment_industry_key FOREIGN KEY (industry_key) REFERENCES dim_industry(industry_key)
);

CREATE TABLE fact_weekly_earnings (
    year INTEGER NOT NULL,
    geo_id INTEGER NOT NULL,
    industry_key INTEGER NOT NULL,
    avg_weekly_earnings REAL,
    CONSTRAINT pk_fact_weekly_earnings PRIMARY KEY (year, geo_id, industry_key),
    CONSTRAINT fk_fact_weekly_earnings_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_weekly_earnings_industry_key FOREIGN KEY (industry_key) REFERENCES dim_industry(industry_key)
);

CREATE TABLE fact_vacancy_region (
    date_key INTEGER NOT NULL,
    geo_id INTEGER NOT NULL,
    job_vacancies REAL,
    payroll_employees REAL,
    job_vacancy_rate REAL,
    CONSTRAINT pk_fact_vacancy_region PRIMARY KEY (date_key, geo_id),
    CONSTRAINT fk_fact_vacancy_region_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_vacancy_region_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id)
);

CREATE TABLE fact_vacancy_industry (
    date_key INTEGER NOT NULL,
    geo_id INTEGER NOT NULL,
    industry_key INTEGER NOT NULL,
    job_vacancies REAL,
    payroll_employees REAL,
    job_vacancy_rate REAL,
    avg_offered_hourly_wage REAL,
    CONSTRAINT pk_fact_vacancy_industry PRIMARY KEY (date_key, geo_id, industry_key),
    CONSTRAINT fk_fact_vacancy_industry_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_vacancy_industry_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_vacancy_industry_industry_key FOREIGN KEY (industry_key) REFERENCES dim_industry(industry_key)
);

CREATE TABLE fact_occupation_employment (
    date_key INTEGER NOT NULL,
    geo_id INTEGER NOT NULL,
    occupation_key INTEGER NOT NULL,
    labour_force_k REAL,
    employment_k REAL,
    full_time_k REAL,
    part_time_k REAL,
    unemployment_k REAL,
    unemployment_rate REAL,
    CONSTRAINT pk_fact_occupation_employment PRIMARY KEY (date_key, geo_id, occupation_key),
    CONSTRAINT fk_fact_occupation_employment_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_occupation_employment_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_occupation_employment_occupation_key FOREIGN KEY (occupation_key) REFERENCES dim_occupation(occupation_key)
);

CREATE TABLE fact_occupation_wages (
    date_key INTEGER NOT NULL,
    geo_id INTEGER NOT NULL,
    occupation_key INTEGER NOT NULL,
    type_of_work TEXT NOT NULL,
    employees_k REAL,
    avg_hourly_wage REAL,
    median_hourly_wage REAL,
    avg_weekly_wage REAL,
    median_weekly_wage REAL,
    CONSTRAINT pk_fact_occupation_wages PRIMARY KEY (date_key, geo_id, occupation_key, type_of_work),
    CONSTRAINT fk_fact_occupation_wages_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_occupation_wages_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_occupation_wages_occupation_key FOREIGN KEY (occupation_key) REFERENCES dim_occupation(occupation_key)
);

CREATE TABLE fact_outlook (
    geo_id INTEGER NOT NULL,
    noc3_key INTEGER NOT NULL,
    year INTEGER NOT NULL,
    employment_forecast REAL,
    annual_growth_pct REAL,
    share_of_region_pct REAL,
    CONSTRAINT pk_fact_outlook PRIMARY KEY (geo_id, noc3_key, year),
    CONSTRAINT fk_fact_outlook_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_outlook_noc3_key FOREIGN KEY (noc3_key) REFERENCES dim_noc3(noc3_key)
);

CREATE INDEX ix_fact_cma_labour_geo_id ON fact_cma_labour(geo_id);
CREATE INDEX ix_fact_industry_employment_industry_key ON fact_industry_employment(industry_key);
CREATE INDEX ix_fact_weekly_earnings_industry_key ON fact_weekly_earnings(industry_key);
CREATE INDEX ix_fact_vacancy_region_geo_id ON fact_vacancy_region(geo_id);
CREATE INDEX ix_fact_vacancy_industry_industry_key ON fact_vacancy_industry(industry_key);
CREATE INDEX ix_fact_occupation_employment_occupation_key ON fact_occupation_employment(occupation_key);
CREATE INDEX ix_fact_occupation_wages_occupation_key ON fact_occupation_wages(occupation_key);
CREATE INDEX ix_fact_outlook_noc3_key ON fact_outlook(noc3_key);
