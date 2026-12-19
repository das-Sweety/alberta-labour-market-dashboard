-- Alberta Labour Market -- load clean CSVs into SQL Server
-- 1) Put the data/clean folder somewhere the SQL Server machine can read.
-- 2) Edit @dir below.  (Azure SQL cannot BULK INSERT from your disk -- use the Import Flat File wizard or scripts/03_load_with_python.py instead.)
DECLARE @dir NVARCHAR(400) = N'C:\alberta-labour\data\clean\';
DECLARE @sql NVARCHAR(MAX);

SET @sql = N'BULK INSERT dbo.dim_date FROM ''' + @dir + N'dim_date.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.dim_geo FROM ''' + @dir + N'dim_geo.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.dim_industry FROM ''' + @dir + N'dim_industry.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.dim_occupation FROM ''' + @dir + N'dim_occupation.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.dim_noc3 FROM ''' + @dir + N'dim_noc3.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_cma_labour FROM ''' + @dir + N'fact_cma_labour.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_industry_employment FROM ''' + @dir + N'fact_industry_employment.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_weekly_earnings FROM ''' + @dir + N'fact_weekly_earnings.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_vacancy_region FROM ''' + @dir + N'fact_vacancy_region.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_vacancy_industry FROM ''' + @dir + N'fact_vacancy_industry.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_occupation_employment FROM ''' + @dir + N'fact_occupation_employment.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_occupation_wages FROM ''' + @dir + N'fact_occupation_wages.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
SET @sql = N'BULK INSERT dbo.fact_outlook FROM ''' + @dir + N'fact_outlook.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;
