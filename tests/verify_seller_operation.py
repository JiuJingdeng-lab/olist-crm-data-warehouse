"""Recompute the two demonstration seller-month snapshots from source CSVs."""
import csv
import subprocess
from collections import defaultdict
from datetime import date, datetime, timedelta
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'data/raw/ecommerce'
CASES = {'2018-03-31': '2018-03-01', '2018-12-31': '2018-08-01'}
COVERAGE = '2018-09-01'


def read(name):
    paths = list(ROOT.rglob(f'olist_{name}_dataset.csv'))
    if len(paths) != 1:
        raise ValueError(f'{name}: expected exactly one CSV')
    with paths[0].open(encoding='utf-8-sig', newline='') as handle:
        return list(csv.DictReader(handle))


def next_month(value):
    return date(value.year + (value.month == 12), 1 if value.month == 12 else value.month + 1, 1)


orders = {r['order_id']: r for r in read('orders')}
items = read('order_items')
expected = {}
for cutoff, last_month in CASES.items():
    limit = datetime.combine(date.fromisoformat(cutoff) + timedelta(days=1), datetime.min.time())
    end_month = date.fromisoformat(last_month)
    monthly = defaultdict(lambda: [set(), Decimal('0'), Decimal('0'), None])
    for item in items:
        order = orders[item['order_id']]
        if order['order_status'] != 'delivered' or not order['order_delivered_customer_date']:
            continue
        purchased = datetime.fromisoformat(order['order_purchase_timestamp'])
        if datetime.fromisoformat(order['order_delivered_customer_date']) >= limit:
            continue
        month = date(purchased.year, purchased.month, 1)
        if month > end_month:
            continue
        values = monthly[(item['seller_id'], month)]
        values[0].add(item['order_id'])
        values[1] += Decimal(item['price'])
        values[2] += Decimal(item['freight_value'])
        values[3] = max(values[3], purchased.date()) if values[3] else purchased.date()
    firsts = {}
    for seller, month in monthly:
        firsts[seller] = min(firsts.get(seller, month), month)
    for seller, first in firsts.items():
        month, previous, last_order = first, 0, None
        while month <= end_month:
            item = monthly.get((seller, month))
            active = int(item is not None)
            if item:
                last_order = item[3]
            state = '沉默' if not active else '首次' if month == first else '持续' if previous else '回流'
            expected[(cutoff, month.isoformat(), seller)] = (
                len(item[0]) if item else 0, item[1] if item else Decimal('0'),
                item[2] if item else Decimal('0'), last_order.isoformat(), first.isoformat(),
                active, previous, state, COVERAGE, last_month)
            previous = active
            month = next_month(month)

query = ("SET hive.execution.engine=mr; SET mapreduce.framework.name=local; "
         "SELECT as_of_date,purchase_month,seller_id,order_cnt,item_amount,freight_amount,"
         "last_purchase_date,first_active_month,active_flag,prev_active_flag,seller_status,coverage_end,last_complete_month "
         "FROM olist_crm.ads_seller_operation_month WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31');")
run = subprocess.run(['wsl.exe', '-d', 'Ubuntu-24.04', '--exec', 'docker', 'exec', 'olist-hive-v2',
                      '/opt/hive/bin/beeline', '-u', 'jdbc:hive2://localhost:10000/default', '-n', 'hive',
                      '--silent=true', '--showHeader=false', '--outputformat=tsv2', '-e', query],
                     capture_output=True, text=True, encoding='utf-8')
if run.returncode:
    raise RuntimeError('Hive query failed: ' + run.stderr[-1600:])
seen = set()
for line in run.stdout.splitlines():
    if not line.strip():
        continue
    fields = line.split('\t')
    if len(fields) != 13:
        raise ValueError('unexpected Hive row format')
    key = tuple(fields[:3])
    value = (int(fields[3]), Decimal(fields[4]), Decimal(fields[5]), fields[6], fields[7],
             int(fields[8]), int(fields[9]), fields[10], fields[11], fields[12])
    if key in seen or key not in expected or value != expected[key]:
        raise AssertionError('duplicate, missing or mismatched seller-month row')
    seen.add(key)
if len(seen) != len(expected):
    raise AssertionError(f'seller-month count mismatch: expected={len(expected)} actual={len(seen)}')
print(f'SELLER OPERATION CHECK OK: {len(seen)} seller-month rows across two demonstration cutoffs')
