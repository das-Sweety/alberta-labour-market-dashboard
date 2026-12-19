"""
01_clean_data.py  --  raw StatCan / Open Alberta files  ->  tidy CSVs in data/clean/

Run with:  python3 -I scripts/01_clean_data.py <raw_dir> <out_dir>
<raw_dir> holds one sub-folder per source table (see README for the layout).
Each output CSV maps 1:1 to a table in sql/02_schema_*.sql.
"""
import re, sys, os
import numpy as np
import pandas as pd
import openpyxl

RAW, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
BAD_STATUS = {"x", "F", "..", "..."}          # suppressed / too unreliable / not available

def read(path, **kw):
    return pd.read_csv(path, encoding="utf-8-sig", dtype=str, **kw)

def to_value(df):
    v = pd.to_numeric(df["VALUE"], errors="coerce")
    v[df["STATUS"].isin(BAD_STATUS)] = np.nan
    return v

def split_code(label):
    """'Utilities [22]' -> ('22', 'Utilities').  No bracket -> (None, label)."""
    m = re.search(r"\s*\[([^\]]*)\]\s*$", label)
    if not m:
        return None, label.strip()
    return re.sub(r"\s+", " ", m.group(1)).strip(), label[:m.start()].strip()

def ym_to_date(s):          # '2026-11' -> '2026-11-01'
    return s + "-01"

# ---------------------------------------------------------------- dim_geo
GEO_ROWS = []
def geo_id(name, gtype, province):
    key = (name, gtype)
    for i, r in enumerate(GEO_ROWS, 1):
        if (r[0], r[1]) == key:
            return i
    GEO_ROWS.append((name, gtype, province))
    return len(GEO_ROWS)

G_CANADA = geo_id("Canada", "Country", None)
G_AB     = geo_id("Alberta", "Province", "Alberta")
G_CAL_CMA = geo_id("Calgary", "CMA", "Alberta")
G_EDM_CMA = geo_id("Edmonton", "CMA", "Alberta")

def er_geo(raw_name):
    n = raw_name.replace(", Alberta", "")
    return geo_id(n, "Economic region", "Alberta")

# ---------------------------------------------------------------- dim_industry
IND = {}                    # code -> [name, level]
def industry_key(label):
    code, name = split_code(label)
    if code is None:
        lab = {"Total, all industries": ("TOTAL", "Total"),
               "Goods-producing sector": ("GOODS", "Aggregate"),
               "Services-producing sector": ("SERVICES", "Aggregate"),
               "Unclassified industries": ("UNCLASSIFIED", "Aggregate")}
        code, level = lab.get(name, (name.upper()[:20], "Aggregate"))
    else:
        # SEPH (14-10-0204-01) writes some sectors as "22,221" / "54,541" / "55,551,5511": the sector and its
        # only subsector are the same thing, so keep the 2-digit sector code. Its total is "11-91N".
        m2 = re.fullmatch(r"(\d\d),\d{3}(?:,\d{4})?", code)
        if m2:
            code = m2.group(1)
        if code == "11-91N":
            code, name = "TOTAL", "Total, all industries"
        if code == "TOTAL":                             level = "Total"
        elif re.fullmatch(r"\d\d|\d\d-\d\d", code):  level = "Sector"
        elif re.fullmatch(r"\d{3}", code):          level = "Subsector"
        elif re.fullmatch(r"\d{4}", code):          level = "Industry group"
        elif "," in code:                           level = "LFS group"
        else:                                       level = "Other"
    if code not in IND:
        IND[code] = [name, level]
    return code
# the SQL tables use an integer surrogate key assigned at the end

# ================================================================= 1. CMA monthly labour force (14-10-0459-01)
print("14-10-0459-01 ...")
d = read(f"{RAW}/t459/14100459.csv")
d = d[(d.GEO.isin(["Calgary, Alberta", "Edmonton, Alberta", "Alberta", "Canada"]))
      & (d.Statistics == "Estimate") & (d["Data type"] == "Seasonally adjusted")].copy()
d["value"] = to_value(d)
gmap = {"Canada": G_CANADA, "Alberta": G_AB, "Calgary, Alberta": G_CAL_CMA, "Edmonton, Alberta": G_EDM_CMA}
d["geo_id"] = d.GEO.map(gmap)
w = d.pivot_table(index=["REF_DATE", "geo_id"], columns="Labour force characteristics", values="value", aggfunc="first").reset_index()
w["date"] = w.REF_DATE.map(ym_to_date)
fact_cma = w.rename(columns={"Population": "population_k", "Labour force": "labour_force_k", "Employment": "employment_k",
                             "Unemployment": "unemployment_k", "Unemployment rate": "unemployment_rate",
                             "Participation rate": "participation_rate", "Employment rate": "employment_rate"})
fact_cma = fact_cma[["date", "geo_id", "population_k", "labour_force_k", "employment_k", "unemployment_k",
                     "unemployment_rate", "participation_rate", "employment_rate"]].sort_values(["geo_id", "date"])
fact_cma.to_csv(f"{OUT}/fact_cma_labour.csv", index=False)

# ================================================================= 2. Annual employment by industry (14-10-0023-01)
print("14-10-0023-01 ...")
d = read(f"{RAW}/t023/14100023.csv")
d = d[d.GEO.isin(["Alberta", "Canada"]) & (d.Gender == "Total - Gender") & (d["Age group"] == "15 years and over")
      & (d.REF_DATE.astype(int) >= 2001)].copy()
d["value"] = to_value(d)
d["industry_code"] = d["North American Industry Classification System (NAICS)"].map(industry_key)
# The LFS table lists 16 mutually exclusive top-level industry groups plus overlapping sub-groups (Durables, Retail trade,
# Mining ...).  Flag the 16 so sector rankings never double count.
LFS_TOP = {"111-112, 1100, 1151-1152", "21, 113-114, 1153, 2100", "22", "23", "31-33", "41, 44-45", "48-49",
           "52, 53", "54", "55, 56", "61", "62", "51, 71", "72", "81", "91"}
d["geo_id"] = d.GEO.map(gmap)
w = d.pivot_table(index=["REF_DATE", "geo_id", "industry_code"], columns="Labour force characteristics", values="value", aggfunc="first").reset_index()
fact_ind_emp = w.rename(columns={"REF_DATE": "year", "Labour force": "labour_force_k", "Employment": "employment_k",
                                 "Full-time employment": "full_time_k", "Part-time employment": "part_time_k",
                                 "Unemployment": "unemployment_k", "Unemployment rate": "unemployment_rate"})
fact_ind_emp = fact_ind_emp[["year", "geo_id", "industry_code", "labour_force_k", "employment_k", "full_time_k",
                             "part_time_k", "unemployment_k", "unemployment_rate"]]

# ================================================================= 3. Annual weekly earnings by industry (14-10-0204-01)
print("14-10-0204-01 ...")
d = read(f"{RAW}/t204/14100204.csv")
d = d[d.GEO.isin(["Alberta", "Canada"]) & (d["Type of employees"] == "All employees")
      & (d.Overtime == "Including overtime") & (d.REF_DATE.astype(int) >= 2001)].copy()
d["value"] = to_value(d)
d["industry_code"] = d["North American Industry Classification System (NAICS)"].map(industry_key)
d["geo_id"] = d.GEO.map(gmap)
fact_earn = (d.rename(columns={"REF_DATE": "year", "value": "avg_weekly_earnings"})
               [["year", "geo_id", "industry_code", "avg_weekly_earnings"]]
               .drop_duplicates(["year", "geo_id", "industry_code"]))

# ================================================================= 4. Job vacancies by economic region (14-10-0398-01)
print("14-10-0398-01 ...")
d = read(f"{RAW}/t398/14100398.csv")
keep = d[d.GEO.str.contains("Alberta") | (d.GEO == "Canada")].copy()
keep["value"] = to_value(keep)
def vgeo(n):
    if n == "Canada": return G_CANADA
    if n == "Alberta": return G_AB
    return er_geo(n)
keep["geo_id"] = keep.GEO.map(vgeo)
w = keep.pivot_table(index=["REF_DATE", "geo_id"], columns="Statistics", values="value", aggfunc="first").reset_index()
w["date"] = w.REF_DATE.map(ym_to_date)
fact_vac_region = w.rename(columns={"Job vacancies": "job_vacancies", "Payroll employees": "payroll_employees",
                                    "Job vacancy rate": "job_vacancy_rate"})[
    ["date", "geo_id", "job_vacancies", "payroll_employees", "job_vacancy_rate"]]

# ================================================================= 5. Job vacancies by industry (14-10-0326-01, ends 2023-Q3)
print("14-10-0326-01 ...")
d = read(f"{RAW}/t326/14100326.csv")
d = d[d.GEO.isin(["Alberta", "Canada"])].copy()
d["industry_code"] = d["North American Industry Classification System (NAICS)"].map(industry_key)
d = d[(d.industry_code == "TOTAL") | d.industry_code.str.fullmatch(r"\d\d|\d\d-\d\d")]
d["value"] = to_value(d)
d["geo_id"] = d.GEO.map(gmap)
w = d.pivot_table(index=["REF_DATE", "geo_id", "industry_code"], columns="Statistics", values="value", aggfunc="first").reset_index()
w["date"] = w.REF_DATE.map(ym_to_date)
fact_vac_ind = w.rename(columns={"Job vacancies": "job_vacancies", "Payroll employees": "payroll_employees",
                                 "Job vacancy rate": "job_vacancy_rate", "Average offered hourly wage": "avg_offered_hourly_wage"})[
    ["date", "geo_id", "industry_code", "job_vacancies", "payroll_employees", "job_vacancy_rate", "avg_offered_hourly_wage"]]

# ================================================================= dim_occupation (hierarchy from 14-10-0426-01 metadata)
print("occupations ...")
meta = open(f"{RAW}/t426/14100426_MetaData.csv", encoding="utf-8-sig").read().splitlines()
import csv
rows = list(csv.reader(meta))
i = next(k for k, r in enumerate(rows) if r and r[0] == "Dimension ID" and "Member Name" in r)
OCC = []          # (member_id, parent_member_id, name, code)
for r in rows[i + 1:]:
    if len(r) >= 5 and r[0] == "4":
        OCC.append((int(r[3]), int(r[4]) if r[4] else None, r[1], r[2].strip("[]")))
occ_code_to_id = {}
for mid, pid, name, code in OCC:
    occ_code_to_id[re.sub(r"\s+", " ", code)] = mid
parent = {mid: pid for mid, pid, _, _ in OCC}
def depth(m):
    n = 0
    while parent.get(m) is not None:
        m = parent[m]; n += 1
    return n
dim_occ = pd.DataFrame([(mid, pid, code, name.replace("Total employees, all occupations", "Total, all occupations"),
                         depth(mid)) for mid, pid, name, code in OCC],
                       columns=["occupation_key", "parent_key", "noc_code", "noc_name", "level"])
assert dim_occ.noc_code.is_unique, "occupation codes must be unique"
# 'Unclassified occupations' appears only in 14-10-0421-01 (no NOC code), so add it as its own row under the total
UNCL = int(dim_occ.occupation_key.max()) + 1
dim_occ.loc[len(dim_occ)] = [UNCL, 1, "UNCLASSIFIED", "Unclassified occupations", 1]
def occ_id(label):
    code, name = split_code(label)
    if code is None and name == "Unclassified occupations":
        return UNCL
    return occ_code_to_id[code]

# ================================================================= 6. Employment by occupation (14-10-0421-01) - chunked, 1.2 GB
print("14-10-0421-01 (chunked) ...")
parts = []
for ch in pd.read_csv(f"{RAW}/t421/14100421.csv", encoding="utf-8-sig", dtype=str, chunksize=500_000):
    ch = ch[ch.GEO.isin(["Alberta", "Canada"]) & (ch.Gender == "Total - Gender") & (ch.REF_DATE >= "2015-01")]
    if len(ch): parts.append(ch)
d = pd.concat(parts); del parts
d["value"] = to_value(d)
d["occupation_key"] = d["National Occupational Classification (NOC)"].map(occ_id)
d["geo_id"] = d.GEO.map(gmap)
w = d.pivot_table(index=["REF_DATE", "geo_id", "occupation_key"], columns="Labour force characteristics", values="value", aggfunc="first").reset_index()
w["date"] = w.REF_DATE.map(ym_to_date)
fact_occ_emp = w.rename(columns={"Labour force": "labour_force_k", "Employment": "employment_k",
                                 "Full-time employment": "full_time_k", "Part-time employment": "part_time_k",
                                 "Unemployment": "unemployment_k", "Unemployment rate": "unemployment_rate"})[
    ["date", "geo_id", "occupation_key", "labour_force_k", "employment_k", "full_time_k", "part_time_k",
     "unemployment_k", "unemployment_rate"]]

# ================================================================= 7. Wages by occupation (14-10-0426-01, pre-filtered on the user's Mac)
print("14-10-0426-01 ...")
d = read(f"{RAW}/t426/14100426_alberta_canada_2015on.csv")
d["value"] = to_value(d)
d["occupation_key"] = d["National Occupational Classification (NOC)"].map(occ_id)
d["geo_id"] = d.GEO.map(gmap)
w = d.pivot_table(index=["REF_DATE", "geo_id", "occupation_key", "Type of work"], columns="Wages", values="value", aggfunc="first").reset_index()
w["date"] = w.REF_DATE.map(ym_to_date)
fact_occ_wage = w.rename(columns={"Type of work": "type_of_work", "Total employees, all wages": "employees_k",
                                  "Average hourly wage rate": "avg_hourly_wage", "Median hourly wage rate": "median_hourly_wage",
                                  "Average weekly wage rate": "avg_weekly_wage", "Median weekly wage rate": "median_weekly_wage"})[
    ["date", "geo_id", "occupation_key", "type_of_work", "employees_k", "avg_hourly_wage", "median_hourly_wage",
     "avg_weekly_wage", "median_weekly_wage"]]

# ================================================================= 8. Occupational Outlook 2023-2033 (Calgary, Edmonton)
print("Occupational outlook ...")
NOC3, OUTLOOK = {}, []
for region, fn in [("Calgary", "calgary.xlsx"), ("Edmonton", "edmonton.xlsx")]:
    ws = openpyxl.load_workbook(f"{RAW}/outlook/{fn}", read_only=True, data_only=True)["Employment"]
    gid = er_geo(region)
    for r in list(ws.iter_rows(values_only=True))[6:]:
        label = r[0]
        if not label or not isinstance(r[1], (int, float)): continue
        if label == "Total":
            code, name = "TOTAL", "Total, all occupations"
        else:
            code, name = label.split(" ", 1)[0], label.split(" ", 1)[1]
        NOC3.setdefault(code, name)
        for j, yr in enumerate(range(2023, 2034)):
            emp = r[1 + j]
            growth = r[12 + j]
            share = r[24 + j]
            OUTLOOK.append((gid, code, yr, emp if isinstance(emp, (int, float)) else None,
                            growth * 100 if isinstance(growth, (int, float)) else None,
                            share if isinstance(share, (int, float)) else None))
fact_outlook = pd.DataFrame(OUTLOOK, columns=["geo_id", "noc3_code", "year", "employment_forecast", "annual_growth_pct", "share_of_region_pct"])
dim_noc3 = pd.DataFrame(sorted(NOC3.items(), key=lambda x: (x[0] != "TOTAL", x[0])), columns=["noc3_code", "noc3_name"])

# ================================================================= finalize dimensions
dim_geo = pd.DataFrame(GEO_ROWS, columns=["geo_name", "geo_type", "province"])
dim_geo.insert(0, "geo_id", range(1, len(dim_geo) + 1))
dim_geo["geo_label"] = np.where(dim_geo.geo_type.isin(["CMA", "Economic region"]),
                                dim_geo.geo_name + " (" + dim_geo.geo_type + ")", dim_geo.geo_name)

ind_codes = sorted(IND, key=lambda c: (IND[c][1] != "Total", c))
dim_ind = pd.DataFrame([(i, c, IND[c][0], IND[c][1], int(c in LFS_TOP)) for i, c in enumerate(ind_codes, 1)],
                       columns=["industry_key", "naics_code", "industry_name", "level", "lfs_top_level"])
ik = dict(zip(dim_ind.naics_code, dim_ind.industry_key))
for f in (fact_ind_emp, fact_earn, fact_vac_ind):
    f["industry_key"] = f.pop("industry_code").map(ik)
fact_ind_emp = fact_ind_emp[["year", "geo_id", "industry_key"] + [c for c in fact_ind_emp.columns if c not in ("year", "geo_id", "industry_key")]]
fact_earn    = fact_earn[["year", "geo_id", "industry_key", "avg_weekly_earnings"]]
fact_vac_ind = fact_vac_ind[["date", "geo_id", "industry_key"] + [c for c in fact_vac_ind.columns if c not in ("date", "geo_id", "industry_key")]]

nk = {c: i for i, c in enumerate(dim_noc3.noc3_code, 1)}
dim_noc3.insert(0, "noc3_key", range(1, len(dim_noc3) + 1))
fact_outlook["noc3_key"] = fact_outlook.pop("noc3_code").map(nk)
fact_outlook = fact_outlook[["geo_id", "noc3_key", "year", "employment_forecast", "annual_growth_pct", "share_of_region_pct"]]

# dim_date : every month 2001-01 .. 2033-12 so annual/forecast/monthly all hang off one calendar
dates = pd.date_range("2001-01-01", "2033-12-01", freq="MS")
dim_date = pd.DataFrame({"date": dates.strftime("%Y-%m-%d"), "year": dates.year, "month": dates.month,
                         "quarter": dates.quarter, "year_month": dates.strftime("%Y-%m"),
                         "month_name": dates.strftime("%b")})
dim_date.insert(0, "date_key", dates.strftime("%Y%m%d").astype(int))
for f in (fact_cma, fact_vac_region, fact_vac_ind, fact_occ_emp, fact_occ_wage):
    f.insert(0, "date_key", pd.to_datetime(f["date"]).dt.strftime("%Y%m%d").astype(int))
    f.drop(columns="date", inplace=True)

tables = {"dim_date": dim_date, "dim_geo": dim_geo, "dim_industry": dim_ind, "dim_occupation": dim_occ, "dim_noc3": dim_noc3,
          "fact_cma_labour": fact_cma, "fact_industry_employment": fact_ind_emp, "fact_weekly_earnings": fact_earn,
          "fact_vacancy_region": fact_vac_region, "fact_vacancy_industry": fact_vac_ind,
          "fact_occupation_employment": fact_occ_emp, "fact_occupation_wages": fact_occ_wage, "fact_outlook": fact_outlook}
for name, df in tables.items():
    df.to_csv(f"{OUT}/{name}.csv", index=False)
    print(f"{name:30s} {len(df):>8,d} rows   nulls: {int(df.isna().sum().sum()):,d}")
