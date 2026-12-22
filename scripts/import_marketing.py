"""Run from project root: python scripts/import_marketing.py [--check]"""
import argparse
import csv
from datetime import date, datetime
from decimal import Decimal
from getpass import getpass
from pathlib import Path

TABLES = {
    "marketing_qualified_leads": "mql_id first_contact_date landing_page_id origin".split(),
    "closed_deals": ("mql_id seller_id sdr_id sr_id won_date business_segment lead_type "
                     "lead_behaviour_profile has_company has_gtin average_stock business_type "
                     "declared_product_catalog_size declared_monthly_revenue").split()
}

def convert(field, value):
    if value == "":
        return None
    if field in ("has_company", "has_gtin"):
        return {"True": 1, "False": 0}[value]
    if field == "declared_product_catalog_size":
        n = Decimal(value)
        if n != int(n):
            raise ValueError(value)
        return int(n)
    if field == "declared_monthly_revenue":
        return Decimal(value)
    if field == "first_contact_date":
        return date.fromisoformat(value)
    if field == "won_date":
        return datetime.fromisoformat(value)
    return value

def read_table(folder, table, fields):
    paths = list(folder.rglob(f"olist_{table}_dataset.csv"))
    if len(paths) != 1:
        raise ValueError(f"Expected one CSV for {table}, found {len(paths)}")
    with paths[0].open(encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f)
        if next(reader) != fields:
            raise ValueError(f"Unexpected columns: {table}")
        rows = [tuple(convert(k,v) for k,v in zip(fields,row,strict=True)) for row in reader]
    if len({r[0] for r in rows}) != len(rows) or any(not r[0] for r in rows):
        raise ValueError(f"Invalid mql_id: {table}")
    print(table, len(rows))
    return rows

def load(data, user):
    import mysql.connector
    db = mysql.connector.connect(host="127.0.0.1", port=3306, user=user,
        password=getpass("MySQL password: "), database="olist_crm", autocommit=False,
        raise_on_warnings=True)
    try:
        with db.cursor() as cur:
            for table in TABLES:
                cur.execute(f"SELECT COUNT(*) FROM {table}")
                if cur.fetchone()[0]:
                    raise ValueError(f"{table} is not empty. Import cancelled.")
            for table, fields in TABLES.items():
                sql = f"INSERT INTO {table} ({','.join(fields)}) VALUES ({','.join(['%s']*len(fields))})"
                rows = data[table]
                for i in range(0,len(rows),500):
                    cur.executemany(sql, rows[i:i+500])
                cur.execute(f"SELECT COUNT(*) FROM {table}")
                if cur.fetchone()[0] != len(rows):
                    raise ValueError(f"Row count mismatch: {table}")
            cur.execute("SELECT COUNT(*) FROM closed_deals JOIN marketing_qualified_leads USING(mql_id)")
            if cur.fetchone()[0] != 842:
                raise ValueError("Join mismatch")
        db.commit()
        print("COMMIT OK: 8000 leads, 842 deals")
    except BaseException:
        db.rollback()
        raise
    finally:
        db.close()

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="Validate CSV only")
    parser.add_argument("--user", default="root")
    parser.add_argument("--raw", type=Path, default=Path(__file__).resolve().parents[1]/"data/raw/marketing")
    args = parser.parse_args()
    data = {t:read_table(args.raw,t,fields) for t,fields in TABLES.items()}
    leads, deals = data.values()
    if (len(leads),len(deals)) != (8000,842) or len({r[1] for r in deals}) != 842:
        raise ValueError("Unexpected Olist sample size or duplicate seller")
    if not {r[0] for r in deals} <= {r[0] for r in leads}:
        raise ValueError("Unmatched deals")
    print("CSV OK")
    if not args.check:
        load(data,args.user)
