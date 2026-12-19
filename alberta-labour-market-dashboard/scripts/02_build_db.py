"""
02_build_db.py -- generates the schema for BOTH dialects from one spec, then builds + loads a SQLite database.

  python3 -I scripts/02_build_db.py <project_root>

Writes:  sql/02_schema_sqlserver.sql   (T-SQL, for SQL Server / Azure SQL)
         sql/02_schema_sqlite.sql      (for local testing / DB Browser for SQLite)
         sql/03_load_sqlserver.sql     (BULK INSERT script)
         db/alberta_labour.sqlite      (ready-to-query database)
"""
import os, re, sqlite3, sys
import pandas as pd

ROOT = sys.argv[1]
CLEAN, SQLDIR, DBDIR = f"{ROOT}/data/clean", f"{ROOT}/sql", f"{ROOT}/db"
os.makedirs(DBDIR, exist_ok=True)

# table -> (primary key columns, foreign keys {col: (ref_table, ref_col)})
SPEC = {
 "dim_date":        (["date_key"], {}),
 "dim_geo":         (["geo_id"], {}),
 "dim_industry":    (["industry_key"], {}),
 "dim_occupation":  (["occupation_key"], {"parent_key": ("dim_occupation", "occupation_key")}),
 "dim_noc3":        (["noc3_key"], {}),
 "fact_cma_labour": (["date_key", "geo_id"], {"date_key": ("dim_date", "date_key"), "geo_id": ("dim_geo", "geo_id")}),
 "fact_industry_employment": (["year", "geo_id", "industry_key"], {"geo_id": ("dim_geo", "geo_id"), "industry_key": ("dim_industry", "industry_key")}),
 "fact_weekly_earnings":     (["year", "geo_id", "industry_key"], {"geo_id": ("dim_geo", "geo_id"), "industry_key": ("dim_industry", "industry_key")}),
 "fact_vacancy_region":      (["date_key", "geo_id"], {"date_key": ("dim_date", "date_key"), "geo_id": ("dim_geo", "geo_id")}),
 "fact_vacancy_industry":    (["date_key", "geo_id", "industry_key"], {"date_key": ("dim_date", "date_key"), "geo_id": ("dim_geo", "geo_id"), "industry_key": ("dim_industry", "industry_key")}),
 "fact_occupation_employment": (["date_key", "geo_id", "occupation_key"], {"date_key": ("dim_date", "date_key"), "geo_id": ("dim_geo", "geo_id"), "occupation_key": ("dim_occupation", "occupation_key")}),
 "fact_occupation_wages":    (["date_key", "geo_id", "occupation_key", "type_of_work"], {"date_key": ("dim_date", "date_key"), "geo_id": ("dim_geo", "geo_id"), "occupation_key": ("dim_occupation", "occupation_key")}),
 "fact_outlook":             (["geo_id", "noc3_key", "year"], {"geo_id": ("dim_geo", "geo_id"), "noc3_key": ("dim_noc3", "noc3_key")}),
}
ORDER = list(SPEC)

def col_type(table, c):
    if table == "dim_date" and c == "date": return "date"
    if c in ("level",) and table == "dim_occupation": return "int"
    if c == "lfs_top_level": return "int"
    if re.search(r"(_key|_id|^year|^month|^quarter)$", c) or c in ("year", "month", "quarter"): return "int"
    if re.search(r"(rate|pct)$", c): return "rate"
    if re.search(r"(_k|wage|earnings|forecast|vacancies|payroll_employees)$", c): return "dec"
    return "text"
SQLITE = {"int": "INTEGER", "text": "TEXT", "rate": "REAL", "dec": "REAL", "date": "TEXT"}
TSQL   = {"int": "INT", "text": "NVARCHAR(200)", "rate": "DECIMAL(8,3)", "dec": "DECIMAL(16,2)", "date": "DATE"}

heads = {t: list(pd.read_csv(f"{CLEAN}/{t}.csv", nrows=0).columns) for t in ORDER}

def ddl(dialect):
    T = SQLITE if dialect == "sqlite" else TSQL
    out = []
    if dialect == "sqlserver":
        out.append("-- Alberta Labour Market -- schema (SQL Server / Azure SQL)\n-- Run after:  CREATE DATABASE AlbertaLabour;  USE AlbertaLabour;\n")
    else:
        out.append("-- Alberta Labour Market -- schema (SQLite, for local testing)\n")
    for t in ORDER:
        pk, fks = SPEC[t]
        lines = []
        for c in heads[t]:
            ty = T[col_type(t, c)]
            nn = " NOT NULL" if c in pk else ""
            lines.append(f"    {c} {ty}{nn}")
        lines.append(f"    CONSTRAINT pk_{t} PRIMARY KEY ({', '.join(pk)})")
        for c, (rt, rc) in fks.items():
            lines.append(f"    CONSTRAINT fk_{t}_{c} FOREIGN KEY ({c}) REFERENCES {rt}({rc})")
        pre = "dbo." if dialect == "sqlserver" else ""
        out.append(f"CREATE TABLE {pre}{t} (\n" + ",\n".join(lines) + "\n);\n")
    # helpful indexes on the foreign keys most queries filter by
    idx = [("fact_cma_labour", "geo_id"), ("fact_industry_employment", "industry_key"), ("fact_weekly_earnings", "industry_key"),
           ("fact_vacancy_region", "geo_id"), ("fact_vacancy_industry", "industry_key"),
           ("fact_occupation_employment", "occupation_key"), ("fact_occupation_wages", "occupation_key"), ("fact_outlook", "noc3_key")]
    for t, c in idx:
        pre = "dbo." if dialect == "sqlserver" else ""
        out.append(f"CREATE INDEX ix_{t}_{c} ON {pre}{t}({c});")
    return "\n".join(out) + "\n"

open(f"{SQLDIR}/02_schema_sqlserver.sql", "w").write(ddl("sqlserver"))
open(f"{SQLDIR}/02_schema_sqlite.sql", "w").write(ddl("sqlite"))

bulk = ["-- Alberta Labour Market -- load clean CSVs into SQL Server",
        "-- 1) Put the data/clean folder somewhere the SQL Server machine can read.",
        "-- 2) Edit @dir below.  (Azure SQL cannot BULK INSERT from your disk -- use the Import Flat File wizard or scripts/03_load_with_python.py instead.)",
        "DECLARE @dir NVARCHAR(400) = N'C:\\alberta-labour\\data\\clean\\';", "DECLARE @sql NVARCHAR(MAX);", ""]
for t in ORDER:
    bulk.append(f"SET @sql = N'BULK INSERT dbo.{t} FROM ''' + @dir + N'{t}.csv'' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''\"'', CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);'; EXEC sp_executesql @sql;")
open(f"{SQLDIR}/03_load_sqlserver.sql", "w").write("\n".join(bulk) + "\n")

# ---- build SQLite
db = f"{DBDIR}/alberta_labour.sqlite"
if os.path.exists(db): os.remove(db)
con = sqlite3.connect(db)
con.execute("PRAGMA foreign_keys = ON")
con.executescript(open(f"{SQLDIR}/02_schema_sqlite.sql").read())
for t in ORDER:
    df = pd.read_csv(f"{CLEAN}/{t}.csv")
    if "date" in df.columns:
        df["date"] = df["date"].astype(str)
    df.to_sql(t, con, if_exists="append", index=False)
    n = con.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
    print(f"{t:30s} loaded {n:>7,d} rows")
con.commit()
bad = con.execute("PRAGMA foreign_key_check").fetchall()
print("foreign key violations:", len(bad))
con.execute("VACUUM"); con.close()
print("db size MB:", round(os.path.getsize(db) / 1e6, 1))
