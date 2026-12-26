import importlib.util
import unittest
from datetime import datetime
from decimal import Decimal
from pathlib import Path

path = Path(__file__).resolve().parents[1] / 'scripts' / 'import_ecommerce.py'
spec = importlib.util.spec_from_file_location('import_ecommerce', path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class EcommerceImportTests(unittest.TestCase):
    def test_types_and_nullable_timestamp(self):
        self.assertIsNone(module.convert('order_approved_at', ''))
        self.assertEqual(module.convert('order_purchase_timestamp', '2018-04-01 12:30:00'),
                         datetime(2018, 4, 1, 12, 30))
        self.assertEqual(module.convert('price', '19.90'), Decimal('19.90'))
        self.assertEqual(module.convert('order_item_id', '2'), 2)
        self.assertEqual(module.convert('order_id', '0001'), '0001')

    def test_invalid_price_and_timestamp_are_rejected(self):
        for field, value in [('price', '-1.00'), ('freight_value', 'nan'),
                             ('price', '1.001'), ('order_purchase_timestamp', 'not-a-date')]:
            with self.subTest(field=field, value=value):
                with self.assertRaises(ValueError):
                    module.convert(field, value)

    def test_rejects_missing_duplicate_and_orphan_keys(self):
        with self.assertRaises(ValueError):
            module.validate_keys('orders', [('',)])
        with self.assertRaises(ValueError):
            module.validate_keys('orders', [('a',), ('a',)])
        with self.assertRaises(ValueError):
            module.validate_relations([('a',)], [('b', 1)])
        module.validate_relations([('a',)], [('a', 1), ('a', 2)])


if __name__ == '__main__':
    unittest.main()
