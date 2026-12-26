"""Compare all Hive order-item rows with the locally supplied transaction CSVs."""
import csv
import subprocess
from datetime import datetime
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'data/raw/ecommerce'


def read(name):
    paths = list(ROOT.rglob(f'olist_{name}_dataset.csv'))
    if len(paths) != 1:
        raise ValueError(f'{name}: expected exactly one CSV')
    with paths[0].open(encoding='utf-8-sig', newline='') as handle:
        return list(csv.DictReader(handle))


orders = {row['order_id']: row for row in read('orders')}
expected = {}
for row in read('order_items'):
    order = orders[row['order_id']]
    key = (row['order_id'], int(row['order_item_id']))
    if key in expected:
        raise AssertionError('duplicate source order-item key')
    expected[key] = (row['product_id'], row['seller_id'], Decimal(row['price']), Decimal(row['freight_value']),
                     order['order_status'], datetime.fromisoformat(order['order_purchase_timestamp']),
                     datetime.fromisoformat(order['order_delivered_customer_date']) if order['order_delivered_customer_date'] else None)

query = ('SET hive.execution.engine=mr; SET mapreduce.framework.name=local; '
         'SELECT order_id,order_item_id,product_id,seller_id,price,freight_value,order_status,'
         'order_purchase_timestamp,order_delivered_customer_date FROM olist_crm.dwd_order_item;')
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
    parts = line.split('\t')
    if len(parts) != 9:
        raise ValueError('unexpected Hive row format')
    key = (parts[0], int(parts[1]))
    values = (parts[2], parts[3], Decimal(parts[4]), Decimal(parts[5]), parts[6], datetime.fromisoformat(parts[7]),
              None if parts[8] == 'NULL' else datetime.fromisoformat(parts[8]))
    if key in seen or key not in expected:
        raise AssertionError('duplicate or unexpected order-item key')
    if values != expected[key]:
        names = ('product_id', 'seller_id', 'price', 'freight_value', 'status', 'purchase', 'delivered')
        bad = [name for name, left, right in zip(names, values, expected[key], strict=True) if left != right]
        details = [(name, left, right) for name, left, right in zip(names, values, expected[key], strict=True)
                   if left != right and name in ('purchase', 'delivered')]
        raise AssertionError(f'mismatched fields: {bad}; time values: {details}')
    seen.add(key)
if len(seen) != len(expected) or len(seen) != 112650:
    raise AssertionError(f'row count mismatch: expected={len(expected)} actual={len(seen)}')
print(f'ORDER ITEM CHECK OK: {len(seen)} rows match the source CSVs')
