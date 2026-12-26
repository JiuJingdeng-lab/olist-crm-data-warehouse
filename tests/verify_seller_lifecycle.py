"""Check monthly lifecycle counts against independently rebuilt seller-month rows."""
import subprocess
from collections import defaultdict
from datetime import date

from verify_seller_operation import expected, next_month

groups = defaultdict(lambda: [0, 0])
metadata = {}
for key, row in expected.items():
    cutoff, month, seller = key
    coverage, last_month = row[8], row[9]
    group = (cutoff, month)
    metadata[group] = (coverage, last_month)
    if row[5]:
        groups[group][0] += 1
        subsequent = next_month(date.fromisoformat(month)).isoformat()
        if subsequent <= last_month and expected.get((cutoff, subsequent, seller), (None,)*6)[5] == 1:
            groups[group][1] += 1
    else:
        groups[group]  # Include months containing only inactive sellers.

query = ("SET hive.execution.engine=mr; SET mapreduce.framework.name=local; "
         "SELECT as_of_date,purchase_month,active_seller_cnt,retained_cnt,retention_rate,coverage_end,last_complete_month "
         "FROM olist_crm.ads_lifecycle_month WHERE as_of_date IN (DATE '2018-03-31',DATE '2018-12-31');")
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
    if len(fields) != 7:
        raise ValueError('unexpected lifecycle row format')
    key = tuple(fields[:2])
    if key in seen or key not in groups:
        raise AssertionError('duplicate or unexpected lifecycle month')
    active, retained = groups[key]
    coverage, last_month = metadata[key]
    next_complete = next_month(date.fromisoformat(key[1])).isoformat() <= last_month
    expected_retained = retained if next_complete else None
    expected_rate = retained / active if next_complete and active else None
    actual_retained = None if fields[3] == 'NULL' else int(fields[3])
    actual_rate = None if fields[4] == 'NULL' else float(fields[4])
    if (int(fields[2]) != active or actual_retained != expected_retained or fields[5:] != [coverage, last_month]
        or (actual_rate is None) != (expected_rate is None)
        or (actual_rate is not None and abs(actual_rate-expected_rate)>1e-9)):
        raise AssertionError(f'lifecycle mismatch in {key}')
    seen.add(key)
if set(groups) != seen:
    raise AssertionError(f'lifecycle months mismatch: expected={len(groups)} actual={len(seen)}')
print(f'LIFECYCLE CHECK OK: {len(seen)} monthly rows across two demonstration cutoffs')
