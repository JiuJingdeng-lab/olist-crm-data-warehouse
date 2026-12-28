"""Create a local Power BI copy and CSV snapshot from the Hive dashboard export."""
import argparse
import csv
import json
import re
import shutil
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = ROOT / 'dashboard' / 'data.js'
REQUIRED = ('channels', 'sales', 'operation', 'lifecycle', 'crm_retention')


def select_snapshot(data, cutoff):
    try:
        if date.fromisoformat(cutoff).isoformat() != cutoff:
            raise ValueError
    except ValueError as exc:
        raise ValueError('Cutoff must be YYYY-MM-DD') from exc
    snap = data.get('snapshots', {}).get(cutoff)
    if not isinstance(snap, dict) or any(not isinstance(snap.get(k), list) or not snap[k] for k in REQUIRED):
        raise ValueError(f'Missing complete Power BI inputs for {cutoff}')
    return snap


def operation_rows(snapshot):
    operations = snapshot['operation']
    lifecycle = snapshot['lifecycle']
    lookup = {}
    for row in lifecycle:
        key = row['month']
        if key in lookup:
            raise ValueError(f'Duplicate lifecycle month: {key}')
        lookup[key] = row
    seen, result = set(), []
    for row in operations:
        month = row['month']
        if month in seen or month not in lookup:
            raise ValueError(f'Duplicate or missing month: {month}')
        seen.add(month)
        item = lookup[month]
        if row['active'] != item['active']:
            raise ValueError(f'Active count mismatch: {month}')
        retained = item['retained']
        if retained is not None and (retained < 0 or retained > item['active']):
            raise ValueError(f'Invalid retention count: {month}')
        result.append({'month': month, 'active': row['active'], 'orders': row['orders'],
                       'retained': retained, 'retention_base': item['active'] if retained is not None else None})
    if seen != set(lookup):
        raise ValueError('Operation and lifecycle months differ')
    return result



def crm_rows(rows):
    seen = set()
    for row in rows:
        key = (row['month'], row['code'])
        if key in seen or not all(key):
            raise ValueError(f'Duplicate or missing CRM group: {key}')
        seen.add(key)
        active, retained = row['active'], row['retained']
        if active is None or active <= 0 or (retained is not None and (retained < 0 or retained > active)):
            raise ValueError(f'Invalid CRM retention: {key}')
    return rows


def write_csv(path, rows, fields):
    with path.open('w', encoding='utf-8-sig', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=fields, extrasaction='ignore')
        writer.writeheader()
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cutoff', default='2018-12-31')
    parser.add_argument('--source', type=Path, default=DEFAULT_SOURCE)
    parser.add_argument('--output', type=Path, required=True, help='New, empty destination for local PBIP and CSVs')
    args = parser.parse_args()
    raw = args.source.read_text(encoding='utf-8')
    prefix = 'window.OLIST_DASHBOARD_DATA = '
    if not raw.startswith(prefix):
        raise ValueError('Unexpected dashboard export format')
    data = json.loads(raw[len(prefix):].strip().removesuffix(';'))
    snapshot = select_snapshot(data, args.cutoff)
    operation = operation_rows(snapshot)
    crm = crm_rows(snapshot['crm_retention'])
    if args.cutoff != '2018-12-31':
        raise ValueError('Current report labels are fixed to 2018-12-31; use that cutoff')
    target = args.output.resolve()
    if target.exists():
        raise FileExistsError(f'Destination already exists: {target}; choose a new directory')
    target.mkdir(parents=True)
    try:
        template = ROOT / 'powerbi'
        shutil.copy2(template / 'Olist.pbip', target / 'Olist.pbip')
        for folder in ('Olist.Report', 'Olist.SemanticModel'):
            shutil.copytree(template / folder, target / folder, ignore=shutil.ignore_patterns('.pbi'))
        feeds = {'Channels': (snapshot['channels'], ['month', 'name', 'leads', 'wins'], 'channels_20181231.csv'),
                 'Sales': (snapshot['sales'], ['month', 'rep', 'signed', 'valid', 'average'], 'Sales.csv'),
                 'Operation': (operation, ['month', 'active', 'orders', 'retained', 'retention_base'], 'Operation.csv'),
                 'CRM': (crm, ['month', 'code', 'active', 'retained'], 'CRM.csv')}
        for table, (rows, fields, filename) in feeds.items():
            csv_path = target / filename
            write_csv(csv_path, rows, fields)
            tmdl = target / 'Olist.SemanticModel' / 'definition' / 'tables' / f'{table}.tmdl'
            text = tmdl.read_text(encoding='utf-8')
            text, count = re.subn(r'File\.Contents\("[^"\r\n]+"\)',
                                  lambda _: 'File.Contents("' + str(csv_path).replace('"', '""') + '")', text)
            if count != 1:
                raise ValueError(f'Unexpected data source count for {table}: {count}')
            tmdl.write_text(text, encoding='utf-8', newline='\n')
    except Exception:
        # Keep partial output for diagnosis; never remove a user directory.
        raise
    print(f'Power BI project created: {target / "Olist.pbip"}')
    print(f'Source snapshot: {args.cutoff}; exported: {data.get("generated_at", "unknown")}')


if __name__ == '__main__':
    main()
