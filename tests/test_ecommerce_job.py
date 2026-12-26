import json
import subprocess
import sys
import unittest
from pathlib import Path

JOB = Path(__file__).resolve().parents[1] / 'infra' / 'crm-job.py'


class EcommerceJobTests(unittest.TestCase):
    def test_columns_and_isolated_batch_destination(self):
        expected = {
            'orders': 'order_id customer_id order_status order_purchase_timestamp order_approved_at order_delivered_carrier_date order_delivered_customer_date order_estimated_delivery_date'.split(),
            'order_items': 'order_id order_item_id product_id seller_id shipping_limit_date price freight_value'.split(),
        }
        for table, fields in expected.items():
            with self.subTest(table=table):
                run = subprocess.run([sys.executable, str(JOB), '127.0.0.1', '/olist/_staging/test', table],
                                     input='test-only', capture_output=True, text=True, check=True)
                task = json.loads(run.stdout)['job']['content'][0]
                reader, writer = task['reader']['parameter'], task['writer']['parameter']
                self.assertEqual(reader['column'], fields)
                self.assertEqual([c['name'] for c in writer['column']], fields)
                self.assertEqual(writer['path'], '/olist/_staging/test/' + table)
                self.assertEqual(writer['writeMode'], 'nonConflict')
                self.assertEqual(writer['fieldDelimiter'], '\t')


if __name__ == '__main__':
    unittest.main()
