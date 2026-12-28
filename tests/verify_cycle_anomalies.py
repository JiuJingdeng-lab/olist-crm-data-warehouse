"""Compare signing-date anomalies in Hive against marketing source CSVs."""
import csv
import subprocess
from datetime import date, datetime
from pathlib import Path

root=Path(__file__).resolve().parents[1]/'data'/'raw'/'marketing'
def rows(name):
    paths=list(root.rglob(f'olist_{name}_dataset.csv'))
    if len(paths)!=1: raise ValueError(f'Expected one {name} CSV')
    with paths[0].open(encoding='utf-8-sig',newline='') as f: return list(csv.DictReader(f))
leads={r['mql_id']:date.fromisoformat(r['first_contact_date']) for r in rows('marketing_qualified_leads')}
expected={}
for deal in rows('closed_deals'):
    first=leads[deal['mql_id']]; won=datetime.fromisoformat(deal['won_date'])
    days=(won.date()-first).days
    if days < 0: expected[deal['mql_id']]=days
sql="SET hive.execution.engine=mr; SET mapreduce.framework.name=local; SELECT mql_id,signed_cycle_days FROM olist_crm.ads_lead_cycle_anomalies;"
r=subprocess.run(['wsl.exe','-d','Ubuntu-24.04','--exec','docker','exec','olist-hive-v2','/opt/hive/bin/beeline','-u','jdbc:hive2://localhost:10000/default','-n','hive','--silent=true','--showHeader=false','--outputformat=tsv2','-e',sql],capture_output=True,text=True,encoding='utf-8')
if r.returncode: raise RuntimeError(r.stderr[-1200:])
actual={}
for line in r.stdout.splitlines():
    if not line.strip(): continue
    key,value=line.split('\t')
    if key in actual: raise AssertionError('Duplicate anomaly')
    actual[key]=int(value)
if actual!=expected: raise AssertionError('Anomaly rows differ from source CSV')
print(f'ANOMALY CHECK OK: {len(actual)} source records')
