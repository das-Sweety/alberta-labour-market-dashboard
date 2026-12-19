"""Load data/clean/*.csv into SQL Server or Azure SQL (works where BULK INSERT does not).
Usage:  python3 scripts/03_load_with_python.py "<ODBC connection string>" data/clean
Needs:  pip install pyodbc pandas   (and Microsoft ODBC Driver 18 for SQL Server)
Run sql/02_schema_sqlserver.sql first. Tables are loaded parents-first so foreign keys hold."""
import sys, glob, os
import pandas as pd, pyodbc

conn_str, folder = sys.argv[1], sys.argv[2]
ORDER = ["dim_date", "dim_geo", "dim_industry", "dim_occupation", "dim_noc3",
         "fact_cma_labour", "fact_industry_employment", "fact_weekly_earnings",
         "fact_vacancy_region", "fact_vacancy_industry",
         "fact_occupation_employment", "fact_occupation_wages", "fact_outlook"]
con = pyodbc.connect(conn_str, autocommit=False)
cur = con.cursor()
cur.fast_executemany = True
for t in ORDER:
    df = pd.read_csv(os.path.join(folder, f"{t}.csv"), dtype=object, keep_default_na=False, na_values=[""])
    df = df.astype(object).where(df.notna(), None)
    cols = ", ".join(f"[{c}]" for c in df.columns)
    marks = ", ".join("?" for _ in df.columns)
    cur.execute(f"DELETE FROM dbo.{t}")
    cur.executemany(f"INSERT INTO dbo.{t} ({cols}) VALUES ({marks})", df.values.tolist())
    con.commit()
    print(f"{t}: {len(df)} rows")
con.close()
