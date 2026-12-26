"""Read-only MySQL verification; prompts locally for a password."""
from getpass import getpass
import mysql.connector

db = mysql.connector.connect(host='127.0.0.1', port=3306, user='root',
    password=getpass('MySQL password: '), database='olist_crm')
try:
    with db.cursor() as cur:
        checks = (
            ('orders', 'SELECT COUNT(*) FROM orders', 99441),
            ('order_items', 'SELECT COUNT(*) FROM order_items', 112650),
            ('distinct_order_ids', 'SELECT COUNT(DISTINCT order_id) FROM orders', 99441),
            ('distinct_item_keys', 'SELECT COUNT(*) FROM (SELECT order_id,order_item_id FROM order_items GROUP BY order_id,order_item_id) x', 112650),
            ('orphan_items', 'SELECT COUNT(*) FROM order_items i LEFT JOIN orders o ON i.order_id=o.order_id WHERE o.order_id IS NULL', 0),
        )
        for label, query, expected in checks:
            cur.execute(query)
            value = cur.fetchone()[0]
            print(f'{label}: {value} (expected {expected})', flush=True)
            if value != expected:
                raise ValueError(f'{label} verification failed')
        cur.execute("SELECT GRANTEE, TABLE_NAME, PRIVILEGE_TYPE FROM information_schema.TABLE_PRIVILEGES "
                    "WHERE TABLE_SCHEMA='olist_crm' AND TABLE_NAME IN ('orders','order_items') "
                    "AND GRANTEE LIKE %s ORDER BY GRANTEE,TABLE_NAME,PRIVILEGE_TYPE", ("'datax'@%",))
        grants = cur.fetchall()
        print('Explicit datax table privileges:', grants if grants else 'none shown', flush=True)
        print('Note: schema-level or global privileges, if any, are not included.', flush=True)
        print('MYSQL TRANSACTION TABLE CHECK OK', flush=True)
finally:
    db.close()
