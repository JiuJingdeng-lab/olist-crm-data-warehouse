"""Compare demonstration activation snapshots to an independent CSV calculation."""
import csv
import subprocess
from collections import defaultdict
from datetime import date, datetime, time, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'data/raw'
CUTOFFS = ('2018-03-31', '2018-12-31')
COVERAGE = datetime(2018, 9, 1)


def read(name):
    paths = list(ROOT.rglob(f'olist_{name}_dataset.csv'))
    if len(paths) != 1:
        raise ValueError(f'{name}: expected exactly one CSV')
    with paths[0].open(encoding='utf-8-sig', newline='') as handle:
        return list(csv.DictReader(handle))


leads = {r['mql_id']: r for r in read('marketing_qualified_leads')}
orders = {r['order_id']: r for r in read('orders')}
seller_orders = defaultdict(set)
for item in read('order_items'):
    seller_orders[item['seller_id']].add(item['order_id'])
groups = defaultdict(lambda: [0, 0, 0, 0])
for deal in read('closed_deals'):
    won = datetime.fromisoformat(deal['won_date'])
    channel = leads[deal['mql_id']]['origin'].strip() or 'unknown'
    for cutoff in CUTOFFS:
        end = datetime.combine(date.fromisoformat(cutoff) + timedelta(days=1), time.min)
        if won >= end:
            continue
        eligible = won + timedelta(days=30) <= min(end, COVERAGE)
        active = False
        if eligible:
            for order_id in seller_orders[deal['seller_id']]:
                order = orders[order_id]
                if order['order_status'] != 'delivered' or not order['order_delivered_customer_date']:
                    continue
                purchase = datetime.fromisoformat(order['order_purchase_timestamp'])
                delivered = datetime.fromisoformat(order['order_delivered_customer_date'])
                if won <= purchase < won + timedelta(days=30) and delivered < end:
                    active = True
                    break
        key = (cutoff, won.strftime('%Y-%m-01'), channel)
        values = groups[key]
        values[0] += 1
        values[1] += eligible
        values[2] += not eligible
        values[3] += active

query = ("SET hive.execution.engine=mr; SET mapreduce.framework.name=local; "
         "SELECT as_of_date,won_month,channel_code,signed_seller_cnt,eligible_30d_cnt,"
         "short_window_cnt,activated_30d_cnt,activation_30d_rate,coverage_end "
         "FROM olist_crm.ads_activation_month WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31');")
run = subprocess.run(['wsl.exe', '-d', 'Ubuntu-24.04', '--exec', 'docker', 'exec', 'olist-hive-v2',
                      '/opt/hive/bin/beeline', '-u', 'jdbc:hive2://localhost:10000/default', '-n', 'hive',
                      '--silent=true', '--showHeader=false', '--outputformat=tsv2', '-e', query],
                     capture_output=True, text=True, encoding='utf-8')
if run.returncode:
    raise RuntimeError('Hive query failed: ' + run.stderr[-1600:])
actual = {}
for line in run.stdout.splitlines():
    if not line.strip():
        continue
    parts = line.split('\t')
    if len(parts) != 9:
        raise ValueError('unexpected Hive row format')
    key = tuple(parts[:3])
    if key in actual:
        raise AssertionError('duplicate activation group')
    counts = tuple(int(x) for x in parts[3:7])
    rate = None if parts[7] == 'NULL' else float(parts[7])
    if parts[8] != '2018-09-01':
        raise AssertionError('coverage boundary mismatch')
    if counts[1] == 0 and rate is not None:
        raise AssertionError('zero eligible denominator should produce NULL')
    if counts[1] and (rate is None or abs(rate-counts[3]/counts[1])>1e-9):
        raise AssertionError('activation rate mismatch')
    actual[key] = counts
if set(groups) != set(actual):
    raise AssertionError(f'group mismatch: expected={len(groups)} actual={len(actual)}')
for key, values in groups.items():
    if tuple(values) != actual[key]:
        raise AssertionError(f'count mismatch in group {key}: expected={values} actual={actual[key]}')
total = [sum(v[i] for k,v in groups.items() if k[0]=='2018-12-31') for i in range(4)]
if total != [842, 760, 82, 126]:
    raise AssertionError(f'unexpected demonstration totals: {total}')
print(f'ACTIVATION CHECK OK: {len(groups)} groups; demonstration totals signed/eligible/short/active = {total}')
