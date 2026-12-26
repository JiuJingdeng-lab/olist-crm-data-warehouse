"""Grant SELECT on the two transaction tables to the existing DataX account.

Stops if the user does not have exactly one existing host entry. No host is created
or altered. The administrator password is read locally and not stored.
"""
from getpass import getpass
import mysql.connector

db = mysql.connector.connect(host='127.0.0.1', port=3306, user='root',
    password=getpass('MySQL administrator password: '), database='olist_crm')
try:
    with db.cursor() as cur:
        cur.execute("SELECT Host FROM mysql.user WHERE User=%s ORDER BY Host", ('datax',))
        hosts = [row[0] for row in cur.fetchall()]
        print(f'Existing datax host entries: {hosts}', flush=True)
        if len(hosts) != 1:
            raise ValueError('Expected exactly one existing datax account; no grant applied')
        host = hosts[0]
        for table in ('orders', 'order_items'):
            cur.execute(f'GRANT SELECT ON `olist_crm`.`{table}` TO %s@%s', ('datax', host))
            print(f'Granted SELECT on {table} to the existing account', flush=True)
        cur.execute('SELECT TABLE_NAME, PRIVILEGE_TYPE FROM information_schema.TABLE_PRIVILEGES '
                    'WHERE TABLE_SCHEMA=%s AND GRANTEE=%s AND PRIVILEGE_TYPE=%s '
                    'AND TABLE_NAME IN (%s,%s)',
                    ('olist_crm', f"'datax'@'{host}'", 'SELECT', 'orders', 'order_items'))
        found = {row[0] for row in cur.fetchall()}
        if found != {'orders', 'order_items'}:
            raise ValueError(f'Could not verify both table grants: {sorted(found)}')
        print('DATAX TABLE GRANTS OK', flush=True)
finally:
    db.close()
