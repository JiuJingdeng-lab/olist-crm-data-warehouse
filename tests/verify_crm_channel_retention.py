"""Independently compare CRM channel retention view with the original CSVs."""
import csv
import subprocess
from collections import defaultdict
from datetime import date, datetime, timedelta
from pathlib import Path

from verify_seller_operation import expected, next_month

root = Path(__file__).resolve().parents[1] / 'data' / 'raw' / 'marketing'
def read(name):
    paths = list(root.rglob('olist_' + name + '_dataset.csv'))
    if len(paths) != 1:
        raise ValueError('Expected exactly one marketing CSV: ' + name)
    with paths[0].open(encoding='utf-8-sig', newline='') as f:
        return list(csv.DictReader(f))
leads = {r['mql_id']: (r['origin'].strip() or 'unknown') for r in read('marketing_qualified_leads')}
deals = {r['seller_id']: (datetime.fromisoformat(r['won_date']), leads[r['mql_id']]) for r in read('closed_deals')}
groups = defaultdict(lambda: [0, 0])
for (cutoff, month, seller), row in expected.items():
    if seller not in deals or not row[5]:
        continue
    signed, channel = deals[seller]
    limit = datetime.combine(date.fromisoformat(cutoff) + timedelta(days=1), datetime.min.time())
    month_date = date.fromisoformat(month)
    if signed >= limit or month_date < next_month(signed.date().replace(day=1)):
        continue
    key = (cutoff, month, channel, row[8], row[9])
    groups[key][0] += 1
    following = next_month(month_date).isoformat()
    if following <= row[9] and expected.get((cutoff, following, seller), (None,)*6)[5] == 1:
        groups[key][1] += 1
query = ("SET hive.execution.engine=mr; SET mapreduce.framework.name=local; "
         "SELECT as_of_date,purchase_month,channel_code,coverage_end,last_complete_month,active_seller_cnt,retained_cnt,retention_rate "
         "FROM olist_crm.ads_crm_channel_retention_month "
         "WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31');")
r = subprocess.run(['wsl.exe','-d','Ubuntu-24.04','--exec','docker','exec','olist-hive-v2',
                    '/opt/hive/bin/beeline','-u','jdbc:hive2://localhost:10000/default','-n','hive',
                    '--silent=true','--showHeader=false','--outputformat=tsv2','-e',query],
                   capture_output=True,text=True,encoding='utf-8')
if r.returncode:
    raise RuntimeError('Hive query failed: '+r.stderr[-1500:])
seen=set()
for line in r.stdout.splitlines():
    if not line.strip(): continue
    fields=line.split('\t')
    if len(fields)!=8: raise ValueError('Unexpected output')
    key=tuple(fields[:5])
    if key in seen or key not in groups: raise AssertionError(f'Unexpected/duplicate group: {key}')
    active,retained=groups[key]
    complete=next_month(date.fromisoformat(key[1])).isoformat() <= key[4]
    got_ret=None if fields[6]=='NULL' else int(fields[6])
    got_rate=None if fields[7]=='NULL' else float(fields[7])
    if int(fields[5])!=active or got_ret!=(retained if complete else None): raise AssertionError(f'Count mismatch: {key}')
    if (got_rate is None)!=(not complete) or (complete and abs(got_rate-retained/active)>1e-9): raise AssertionError(f'Rate mismatch: {key}')
    seen.add(key)
if seen!=set(groups): raise AssertionError(f'Groups differ: expected {len(groups)} actual {len(seen)}')
print(f'CRM CHANNEL RETENTION OK: {len(seen)} independent groups')
