"""Validate or import the two transaction CSVs; never overwrite existing rows.

Run from the project root: python scripts/import_ecommerce.py --check
To import after creating and inspecting the MySQL tables, omit --check.
"""
import argparse
import csv
from datetime import datetime
from decimal import Decimal, InvalidOperation
from getpass import getpass
from pathlib import Path

TABLES = {
    'orders': ('order_id customer_id order_status order_purchase_timestamp order_approved_at '
               'order_delivered_carrier_date order_delivered_customer_date order_estimated_delivery_date').split(),
    'order_items': ('order_id order_item_id product_id seller_id shipping_limit_date price freight_value').split(),
}
OPTIONAL = {'order_approved_at', 'order_delivered_carrier_date', 'order_delivered_customer_date'}
TIMESTAMPS = {'order_purchase_timestamp', 'order_approved_at', 'order_delivered_carrier_date',
              'order_delivered_customer_date', 'order_estimated_delivery_date', 'shipping_limit_date'}
MYSQL_TYPES = {
    'order_id': 'char(32)', 'customer_id': 'char(32)', 'order_status': 'varchar(32)',
    'order_purchase_timestamp': 'datetime', 'order_approved_at': 'datetime',
    'order_delivered_carrier_date': 'datetime', 'order_delivered_customer_date': 'datetime',
    'order_estimated_delivery_date': 'datetime', 'order_item_id': 'int',
    'product_id': 'char(32)', 'seller_id': 'char(32)', 'shipping_limit_date': 'datetime',
    'price': 'decimal(12,2)', 'freight_value': 'decimal(12,2)',
}


def convert(field, value):
    if value == '':
        if field in OPTIONAL:
            return None
        raise ValueError(f'{field} is empty')
    if field in TIMESTAMPS:
        return datetime.strptime(value, '%Y-%m-%d %H:%M:%S')
    if field in {'price', 'freight_value'}:
        try:
            amount = Decimal(value)
        except InvalidOperation as exc:
            raise ValueError(f'invalid {field}') from exc
        if not amount.is_finite() or amount < 0 or amount.as_tuple().exponent < -2 or amount >= Decimal('10000000000'):
            raise ValueError(f'invalid {field}')
        return amount
    if field == 'order_item_id':
        number = int(value)
        if number <= 0 or number > 2147483647:
            raise ValueError('invalid order_item_id')
        return number
    if not value.strip():
        raise ValueError(f'{field} is blank')
    if field.endswith('_id') and len(value) > 32:
        raise ValueError(f'{field} exceeds 32 characters')
    if field == 'order_status' and len(value) > 32:
        raise ValueError('order_status exceeds 32 characters')
    return value


def validate_keys(table, keys):
    seen = set()
    for key in keys:
        if any(value is None or (isinstance(value, str) and not value.strip()) for value in key):
            raise ValueError(f'{table}: blank key')
        if key in seen:
            raise ValueError(f'{table}: duplicate key')
        seen.add(key)


def validate_relations(orders, items):
    order_ids = {row[0] for row in orders}
    if any(row[0] not in order_ids for row in items):
        raise ValueError('order_items contains an order_id absent from orders')


def read_table(folder, table, fields):
    paths = list(folder.rglob(f'olist_{table}_dataset.csv'))
    if len(paths) != 1:
        raise ValueError(f'{table}: expected exactly one CSV, found {len(paths)}')
    with paths[0].open(encoding='utf-8-sig', newline='') as handle:
        reader = csv.reader(handle)
        if next(reader) != fields:
            raise ValueError(f'{table}: unexpected column names or order')
        rows = [tuple(convert(field, value) for field, value in zip(fields, row, strict=True)) for row in reader]
    if not rows:
        raise ValueError(f'{table}: CSV is empty')
    width = 2 if table == 'order_items' else 1
    validate_keys(table, (row[:width] for row in rows))
    print(f'{table}: {len(rows)} rows, keys valid')
    return rows


def validate_mysql_table(cur, table, fields, allow_missing=False):
    cur.execute('SELECT ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA=%s AND TABLE_NAME=%s',
                ('olist_crm', table))
    result = cur.fetchone()
    if not result and allow_missing:
        return False
    if not result or not result[0] or result[0].lower() != 'innodb':
        raise ValueError(f'{table}: expected an existing InnoDB table; import stopped')
    cur.execute(f'SHOW COLUMNS FROM `{table}`')
    columns = cur.fetchall()
    if ([column[0] for column in columns] != fields
        or any(column[1].lower() != MYSQL_TYPES[column[0]]
               or column[2] != ('YES' if column[0] in OPTIONAL else 'NO') for column in columns)):
        raise ValueError(f'{table}: MySQL schema differs; import stopped')
    cur.execute(f"SHOW INDEX FROM `{table}` WHERE Key_name='PRIMARY'")
    primary = [row[4] for row in sorted(cur.fetchall(), key=lambda row: row[3])]
    if primary != (['order_id', 'order_item_id'] if table == 'order_items' else ['order_id']):
        raise ValueError(f'{table}: unexpected primary key; import stopped')
    cur.execute(f'SELECT COUNT(*) FROM `{table}`')
    if cur.fetchone()[0] != 0:
        raise ValueError(f'{table}: table is not empty; import stopped')
    return True


def load(data, user, create_missing=False):
    import mysql.connector
    db = mysql.connector.connect(host='127.0.0.1', port=3306, user=user,
        password=getpass('MySQL password: '), database='olist_crm', autocommit=False,
        raise_on_warnings=True)
    try:
        with db.cursor() as cur:
            existing = {}
            for table, fields in TABLES.items():
                existing[table] = validate_mysql_table(cur, table, fields, allow_missing=create_missing)
            if create_missing and not all(existing.values()):
                ddl = (Path(__file__).resolve().parents[1] / 'sql/09_create_ecommerce_tables.sql').read_text(encoding='utf-8')
                statements = [part.strip() for part in ddl.split(';') if part.strip()]
                creates = [s for s in statements if s.startswith('CREATE TABLE IF NOT EXISTS ')]
                if len(creates) != 2 or any(not s.startswith(f'CREATE TABLE IF NOT EXISTS {table} (')
                                            for s, table in zip(creates, TABLES, strict=True)):
                    raise ValueError('Unexpected DDL; import stopped')
                for statement, table in zip(creates, TABLES, strict=True):
                    if not existing[table]:
                        cur.execute(statement)
                for table, fields in TABLES.items():
                    validate_mysql_table(cur, table, fields)
            for table, fields in TABLES.items():
                names = ','.join(f'`{field}`' for field in fields)
                placeholders = ','.join(['%s'] * len(fields))
                sql = f'INSERT INTO `{table}` ({names}) VALUES ({placeholders})'
                rows = data[table]
                for offset in range(0, len(rows), 500):
                    cur.executemany(sql, rows[offset:offset + 500])
                cur.execute(f'SELECT COUNT(*) FROM `{table}`')
                if cur.fetchone()[0] != len(rows):
                    raise ValueError(f'{table}: row count mismatch')
        db.commit()
        print('COMMIT OK: orders and order_items')
    except BaseException:
        db.rollback()
        raise
    finally:
        db.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true', help='validate CSVs only; do not connect to MySQL')
    parser.add_argument('--user', default='root')
    parser.add_argument('--create-missing', action='store_true', help='create missing target tables after checking existing ones')
    parser.add_argument('--raw', type=Path, default=Path(__file__).resolve().parents[1] / 'data/raw/ecommerce')
    args = parser.parse_args()
    data = {table: read_table(args.raw, table, fields) for table, fields in TABLES.items()}
    validate_relations(data['orders'], data['order_items'])
    print('CSV OK: all order items have an order')
    if not args.check:
        load(data, args.user, create_missing=args.create_missing)


if __name__ == '__main__':
    main()
