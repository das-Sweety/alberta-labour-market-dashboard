"""Run every query in sql/04_portfolio_queries.sql against the SQLite DB and print the results."""
import re, sqlite3, sys
root = sys.argv[1]
sql = open(f"{root}/sql/04_portfolio_queries.sql").read()
con = sqlite3.connect(f"{root}/db/alberta_labour.sqlite")
blocks = [b for b in re.split(r"/\* -{20,}\n\s+(Q\d)", sql)[1:]]
for qid, body in zip(blocks[0::2], blocks[1::2]):
    title = body.split("\n")[0].strip()
    stmt = body[body.index("*/") + 2:].strip().rstrip(";")
    cur = con.execute(stmt)
    cols = [c[0] for c in cur.description]
    rows = cur.fetchall()
    print(f"\n=== {qid} {title}  ({len(rows)} rows)")
    print(" | ".join(cols))
    for r in rows[:int(sys.argv[2]) if len(sys.argv) > 2 else 12]:
        print(" | ".join("" if v is None else str(v) for v in r))
