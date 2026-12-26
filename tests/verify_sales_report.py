"""Independently compare Hive sales snapshots with the two local source CSVs."""
import csv
import statistics
import subprocess
from collections import defaultdict
from datetime import date, datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / 'data/raw/marketing'
DATES = ('2018-03-31', '2018-12-31')


def read_csv(name):
    paths = list(RAW.rglob(f'olist_{name}_dataset.csv'))
    if len(paths) != 1:
        raise ValueError(f'{name}: expected exactly one CSV')
    with paths[0].open(encoding='utf-8-sig', newline='') as handle:
        return list(csv.DictReader(handle))


leads = {r['mql_id']: date.fromisoformat(r['first_contact_date'])
         for r in read_csv('marketing_qualified_leads')}
groups = defaultdict(lambda: {'sellers': set(), 'cycles': []})
negative_cycles = 0
for row in read_csv('closed_deals'):
    signed_at = datetime.fromisoformat(row['won_date'])
    days = (signed_at.date() - leads[row['mql_id']]).days
    if days < 0:
        negative_cycles += 1
    for cutoff in DATES:
        if signed_at.date() <= date.fromisoformat(cutoff):
            key = (cutoff, signed_at.strftime('%Y-%m-01'), row['sr_id'])
            groups[key]['sellers'].add(row['seller_id'])
            if days >= 0:
                groups[key]['cycles'].append(days)

query = ("SET hive.execution.engine=mr; SET mapreduce.framework.name=local; "
         "SELECT as_of_date,won_month,sr_id,signed_seller_cnt,valid_cycle_cnt,"
         "avg_cycle_days,median_cycle_days FROM olist_crm.ads_sales_month "
         "WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31');")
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
    if len(parts) != 7:
        raise ValueError(f'unexpected Hive row: {line!r}')
    key = tuple(parts[:3])
    if key in actual:
        raise AssertionError(f'duplicate group: {key}')
    actual[key] = (int(parts[3]), int(parts[4]),
                   None if parts[5] == 'NULL' else float(parts[5]),
                   None if parts[6] == 'NULL' else float(parts[6]))

if set(groups) != set(actual):
    raise AssertionError(f'group mismatch: expected={len(groups)} actual={len(actual)}')
for key, item in groups.items():
    cycles = item['cycles']
    expected = (len(item['sellers']), len(cycles),
                statistics.mean(cycles) if cycles else None,
                statistics.median(cycles) if cycles else None)
    for x, y in zip(expected, actual[key], strict=True):
        if (x is None) != (y is None) or (x is not None and abs(x-y)>1e-8):
            raise AssertionError(f'mismatch in group {key}: expected={expected} actual={actual[key]}')
if sum(len(v['sellers']) for k, v in groups.items() if k[0] == '2018-12-31') != 842 or negative_cycles != 1:
    raise AssertionError('unexpected source sample size or negative-cycle count')
print(f'SALES CHECK OK: {len(groups)} groups across two cutoffs; 842 signed sellers; {negative_cycles} negative cycle')
