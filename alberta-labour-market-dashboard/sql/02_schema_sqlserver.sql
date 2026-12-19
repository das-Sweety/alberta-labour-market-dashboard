-- Alberta Labour Market -- schema (SQL Server / Azure SQL)
-- Run after:  CREATE DATABASE AlbertaLabour;  USE AlbertaLabour;

CREATE TABLE dbo.dim_date (
    date_key INT NOT NULL,
    date DATE,
    year INT,
    month INT,
    quarter INT,
    year_month NVARCHAR(200),
    month_name NVARCHAR(200),
    CONSTRAINT pk_dim_date PRIMARY KEY (date_key)
);

CREATE TABLE dbo.dim_geo (
    geo_id INT NOT NULL,
    geo_name NVARCHAR(200),
    geo_type NVARCHAR(200),
    province NVARCHAR(200),
    geo_label NVARCHAR(200),
    CONSTRAINT pk_dim_geo PRIMARY KEY (geo_id)
);

CREATE TABLE dbo.dim_industry (
    industry_key INT NOT NULL,
    naics_code NVARCHAR(200),
    industry_name NVARCHAR(200),
    level NVARCHAR(200),
    lfs_top_level INT,
    CONSTRAINT pk_dim_industry PRIMARY KEY (industry_key)
);

CREATE TABLE dbo.dim_occupation (
    occupation_key INT NOT NULL,
    parent_key INT,
    noc_code NVARCHAR(200),
    noc_name NVARCHAR(200),
    level INT,
    CONSTRAINT pk_dim_occupation PRIMARY KEY (occupation_key),
    CONSTRAINT fk_dim_occupation_parent_key FOREIGN KEY (parent_key) REFERENCES dim_occupation(occupation_key)
);

CREATE TABLE dbo.dim_noc3 (
    noc3_key INT NOT NULL,
    noc3_code NVARCHAR(200),
    noc3_name NVARCHAR(200),
    CONSTRAINT pk_dim_noc3 PRIMARY KEY (noc3_key)
);

CREATE TABLE dbo.fact_cma_labour (
    date_key INT NOT NULL,
    geo_id INT NOT NULL,
    population_k DECIMAL(16,2),
    labour_force_k DECIMAL(16,2),
    employment_k DECIMAL(16,2),
    unemployment_k DECIMAL(16,2),
    unemployment_rate DECIMAL(8,3),
    participation_rate DECIMAL(8,3),
    employment_rate DECIMAL(8,3),
    CONSTRAINT pk_fact_cma_labour PRIMARY KEY (date_key, geo_id),
    CONSTRAINT fk_fact_cma_labour_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_cma_labour_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id)
);

CREATE TABLE dbo.fact_industry_employment (
    year INT NOT NULL,
    geo_id INT NOT NULL,
    industry_key INT NOT NULL,
    labour_force_k DECIMAL(16,2),
    employment_k DECIMAL(16,2),
    full_time_k DECIMAL(16,2),
    part_time_k DECIMAL(16,2),
    unemployment_k DECIMAL(16,2),
    unemployment_rate DECIMAL(8,3),
    CONSTRAINT pk_fact_industry_employment PRIMARY KEY (year, geo_id, industry_key),
    CONSTRAINT fk_fact_industry_employment_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_industry_employment_industry_key FOREIGN KEY (industry_key) REFERENCES dim_industry(industry_key)
);

CREATE TABLE dbo.fact_weekly_earnings (
    year INT NOT NULL,
    geo_id INT NOT NULL,
    industry_key INT NOT NULL,
    avg_weekly_earnings DECIMAL(16,2),
    CONSTRAINT pk_fact_weekly_earnings PRIMARY KEY (year, geo_id, industry_key),
    CONSTRAINT fk_fact_weekly_earnings_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_weekly_earnings_industry_key FOREIGN KEY (industry_key) REFERENCES dim_industry(industry_key)
);

CREATE TABLE dbo.fact_vacancy_region (
    date_key INT NOT NULL,
    geo_id INT NOT NULL,
    job_vacancies DECIMAL(16,2),
    payroll_employees DECIMAL(16,2),
    job_vacancy_rate DECIMAL(8,3),
    CONSTRAINT pk_fact_vacancy_region PRIMARY KEY (date_key, geo_id),
    CONSTRAINT fk_fact_vacancy_region_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_vacancy_region_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id)
);

CREATE TABLE dbo.fact_vacancy_industry (
    date_key INT NOT NULL,
    geo_id INT NOT NULL,
    industry_key INT NOT NULL,
    job_vacancies DECIMAL(16,2),
    payroll_employees DECIMAL(16,2),
    job_vacancy_rate DECIMAL(8,3),
    avg_offered_hourly_wage DECIMAL(16,2),
    CONSTRAINT pk_fact_vacancy_industry PRIMARY KEY (date_key, geo_id, industry_key),
    CONSTRAINT fk_fact_vacancy_industry_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_vacancy_industry_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_vacancy_industry_industry_key FOREIGN KEY (industry_key) REFERENCES dim_industry(industry_key)
);

CREATE TABLE dbo.fact_occupation_employment (
    date_key INT NOT NULL,
    geo_id INT NOT NULL,
    occupation_key INT NOT NULL,
    labour_force_k DECIMAL(16,2),
    employment_k DECIMAL(16,2),
    full_time_k DECIMAL(16,2),
    part_time_k DECIMAL(16,2),
    unemployment_k DECIMAL(16,2),
    unemployment_rate DECIMAL(8,3),
    CONSTRAINT pk_fact_occupation_employment PRIMARY KEY (date_key, geo_id, occupation_key),
    CONSTRAINT fk_fact_occupation_employment_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_occupation_employment_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_occupation_employment_occupation_key FOREIGN KEY (occupation_key) REFERENCES dim_occupation(occupation_key)
);

CREATE TABLE dbo.fact_occupation_wages (
    date_key INT NOT NULL,
    geo_id INT NOT NULL,
    occupation_key INT NOT NULL,
    type_of_work NVARCHAR(200) NOT NULL,
    employees_k DECIMAL(16,2),
    avg_hourly_wage DECIMAL(16,2),
    median_hourly_wage DECIMAL(16,2),
    avg_weekly_wage DECIMAL(16,2),
    median_weekly_wage DECIMAL(16,2),
    CONSTRAINT pk_fact_occupation_wages PRIMARY KEY (date_key, geo_id, occupation_key, type_of_work),
    CONSTRAINT fk_fact_occupation_wages_date_key FOREIGN KEY (date_key) REFERENCES dim_date(date_key),
    CONSTRAINT fk_fact_occupation_wages_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_occupation_wages_occupation_key FOREIGN KEY (occupation_key) REFERENCES dim_occupation(occupation_key)
);

CREATE TABLE dbo.fact_outlook (
    geo_id INT NOT NULL,
    noc3_key INT NOT NULL,
    year INT NOT NULL,
    employment_forecast DECIMAL(16,2),
    annual_growth_pct DECIMAL(8,3),
    share_of_region_pct DECIMAL(8,3),
    CONSTRAINT pk_fact_outlook PRIMARY KEY (geo_id, noc3_key, year),
    CONSTRAINT fk_fact_outlook_geo_id FOREIGN KEY (geo_id) REFERENCES dim_geo(geo_id),
    CONSTRAINT fk_fact_outlook_noc3_key FOREIGN KEY (noc3_key) REFERENCES dim_noc3(noc3_key)
);

CREATE INDEX ix_fact_cma_labour_geo_id ON dbo.fact_cma_labour(geo_id);
CREATE INDEX ix_fact_industry_employment_industry_key ON dbo.fact_industry_employment(industry_key);
CREATE INDEX ix_fact_weekly_earnings_industry_key ON dbo.fact_weekly_earnings(industry_key);
CREATE INDEX ix_fact_vacancy_region_geo_id ON dbo.fact_vacancy_region(geo_id);
CREATE INDEX ix_fact_vacancy_industry_industry_key ON dbo.fact_vacancy_industry(industry_key);
CREATE INDEX ix_fact_occupation_employment_occupation_key ON dbo.fact_occupation_employment(occupation_key);
CREATE INDEX ix_fact_occupation_wages_occupation_key ON dbo.fact_occupation_wages(occupation_key);
CREATE INDEX ix_fact_outlook_noc3_key ON dbo.fact_outlook(noc3_key);
