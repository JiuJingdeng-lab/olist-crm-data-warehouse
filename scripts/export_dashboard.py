"""Export aggregate Hive views for the local, offline dashboard."""
import json
import subprocess
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'dashboard' / 'data.js'

# Columns are deliberately aggregate-only. Data remains on this machine.
QUERIES = {
    'channels': ("SELECT as_of_date,contact_month,channel_code,channel_name,lead_cnt,won_lead_cnt,same_month_won_cnt FROM olist_crm.ads_channel_conversion_month",
                 ('date','month','code','name','leads','wins','same'), {'leads','wins','same'}),
    'sales': ("SELECT as_of_date,won_month,sr_id,signed_seller_cnt,valid_cycle_cnt,avg_cycle_days,median_cycle_days FROM olist_crm.ads_sales_month",
              ('date','month','rep','signed','valid','average','median'), {'signed','valid','average','median'}),
    'activation': ("SELECT as_of_date,won_month,channel_code,channel_name,signed_seller_cnt,eligible_30d_cnt,short_window_cnt,activated_30d_cnt,activation_30d_rate,coverage_end FROM olist_crm.ads_activation_month",
                   ('date','month','code','name','signed','eligible','short','activated','rate','coverage'), {'signed','eligible','short','activated','rate'}),
    'operation': ("SELECT as_of_date,purchase_month,coverage_end,last_complete_month,SUM(active_flag),SUM(CASE WHEN seller_status='首次' THEN 1 ELSE 0 END),SUM(CASE WHEN seller_status='持续' THEN 1 ELSE 0 END),SUM(CASE WHEN seller_status='回流' THEN 1 ELSE 0 END),SUM(CASE WHEN seller_status='沉默' THEN 1 ELSE 0 END),SUM(order_cnt),SUM(item_amount),SUM(freight_amount) FROM olist_crm.ads_seller_operation_month GROUP BY as_of_date,purchase_month,coverage_end,last_complete_month",
                  ('date','month','coverage','last_month','active','first','continuous','returning','silent','orders','amount','freight'), {'active','first','continuous','returning','silent','orders','amount','freight'}),
    'lifecycle': ("SELECT as_of_date,purchase_month,active_seller_cnt,retained_cnt,retention_rate,coverage_end,last_complete_month FROM olist_crm.ads_lifecycle_month",
                  ('date','month','active','retained','rate','coverage','last_month'), {'active','retained','rate'}),
    'crm_retention': ("SELECT as_of_date,purchase_month,channel_code,active_seller_cnt,retained_cnt,retention_rate,coverage_end,last_complete_month FROM olist_crm.ads_crm_channel_retention_month",
                      ('date','month','code','active','retained','rate','coverage','last_month'), {'active','retained','rate'}),
}


def parse_tsv(text, columns, numeric):
    rows = []
    for line in text.splitlines():
        if not line.strip():
            continue
        values = line.split('\t')
        if len(values) != len(columns):
            raise ValueError(f'Unexpected Hive output: expected {len(columns)} columns, got {len(values)}')
        row = {}
        for name, value in zip(columns, values, strict=True):
            row[name] = None if value == 'NULL' else float(value) if name in numeric else value
        rows.append(row)
    return rows


def build_batch_query(queries):
    """Read all feeds in one Beeline session; markers delimit each result."""
    return '\n'.join(f"SELECT '__OLIST_FEED_{name}__';\n{sql};"
                     for name, (sql, _, _) in queries.items())


def parse_batched_feeds(text, queries):
    """Reject missing, duplicated, or out-of-order result boundaries."""
    names = list(queries)
    blocks = {name: [] for name in names}
    seen = []
    current = None
    for line in text.splitlines():
        if not line.strip():
            continue
        if line.startswith('__OLIST_FEED_') and line.endswith('__'):
            name = line[len('__OLIST_FEED_'):-2]
            if len(seen) >= len(names) or name != names[len(seen)]:
                raise ValueError('Unexpected or repeated dashboard feed boundary')
            seen.append(name)
            current = name
        elif current is None:
            raise ValueError('Data before first dashboard feed boundary')
        else:
            blocks[current].append(line)
    if seen != names:
        raise ValueError('Missing dashboard feed boundary')
    return {name: parse_tsv('\n'.join(blocks[name]), columns, numeric)
            for name, (_, columns, numeric) in queries.items()}


def build_snapshots(feeds):
    dates = None
    for name in QUERIES:
        available = {row['date'] for row in feeds[name] if row['date']}
        dates = available if dates is None else dates & available
    if not dates:
        raise ValueError('No cutoff has data in all report views')
    return {'snapshots': {day: {name: [r for r in feeds[name] if r['date'] == day]
                                 for name in QUERIES} for day in sorted(dates)}}


def query_hive(sql):
    command = ['wsl.exe', '-d', 'Ubuntu-24.04', '--exec', 'docker', 'exec', 'olist-hive-v2',
               '/opt/hive/bin/beeline', '-u', 'jdbc:hive2://localhost:10000/default', '-n', 'hive',
               '--silent=true', '--showHeader=false', '--outputformat=tsv2', '-e',
               'SET hive.execution.engine=mr; SET mapreduce.framework.name=local; ' + sql + ';']
    result = subprocess.run(command, capture_output=True, text=True, encoding='utf-8')
    if result.returncode:
        raise RuntimeError('Hive query failed; no dashboard data was replaced.\n' + result.stderr[-1200:])
    return result.stdout


def main():
    print('Reading all dashboard feeds in one Hive session...', flush=True)
    feeds = parse_batched_feeds(query_hive(build_batch_query(QUERIES)), QUERIES)
    result = build_snapshots(feeds)
    result['generated_at'] = datetime.now(timezone(timedelta(hours=8))).isoformat(timespec='seconds')
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    # Replace only after every report has been fetched and parsed successfully.
    temporary = None
    try:
        with tempfile.NamedTemporaryFile('w', encoding='utf-8', newline='\n',
                                         dir=OUTPUT.parent, suffix='.tmp', delete=False) as handle:
            temporary = Path(handle.name)
            handle.write('window.OLIST_DASHBOARD_DATA = ')
            json.dump(result, handle, ensure_ascii=False, separators=(',', ':'), allow_nan=False)
            handle.write(';\n')
        temporary.replace(OUTPUT)
    finally:
        if temporary is not None and temporary.exists():
            temporary.unlink()
    print('Dashboard data ready for: ' + ', '.join(result['snapshots']))


if __name__ == '__main__':
    main()
