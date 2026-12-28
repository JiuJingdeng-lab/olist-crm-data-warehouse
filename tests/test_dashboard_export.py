import importlib.util
import unittest
from pathlib import Path

path = Path(__file__).resolve().parents[1] / 'scripts' / 'export_dashboard.py'
spec = importlib.util.spec_from_file_location('export_dashboard', path)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class DashboardExportTests(unittest.TestCase):
    def test_parse_tsv_converts_null_and_preserves_zero(self):
        rows = module.parse_tsv('2018-03-31\t0\tNULL\n', ('date', 'count', 'rate'), {'count', 'rate'})
        self.assertEqual(rows, [{'date': '2018-03-31', 'count': 0.0, 'rate': None}])

    def test_only_complete_snapshots_are_exposed(self):
        feeds = {name: [{'date': '2018-03-31'}] for name in module.QUERIES}
        feeds['sales'].append({'date': '2018-12-31'})
        data = module.build_snapshots(feeds)
        self.assertEqual(list(data['snapshots']), ['2018-03-31'])
        self.assertEqual(set(data['snapshots']['2018-03-31']), set(module.QUERIES))

    def test_malformed_rows_and_missing_complete_snapshot_are_rejected(self):
        with self.assertRaises(ValueError):
            module.parse_tsv('a\tb\tc', ('one', 'two'), set())
        with self.assertRaises(ValueError):
            module.build_snapshots({name: [] for name in module.QUERIES})

    def test_batch_parser_checks_order_and_converts_each_feed(self):
        queries = {'a': ('SELECT 1', ('date', 'value'), {'value'}),
                   'b': ('SELECT 2', ('date', 'value'), {'value'})}
        text = '__OLIST_FEED_a__\n2018-01-01\t0\n__OLIST_FEED_b__\n2018-01-01\tNULL\n'
        rows = module.parse_batched_feeds(text, queries)
        self.assertEqual(rows['a'][0]['value'], 0.0)
        self.assertIsNone(rows['b'][0]['value'])
        with self.assertRaises(ValueError):
            module.parse_batched_feeds(text.replace('__OLIST_FEED_b__', '__OLIST_FEED_a__'), queries)

    def test_batch_query_contains_each_marker_and_query(self):
        queries = {'a': ('SELECT 1', ('value',), set()), 'b': ('SELECT 2', ('value',), set())}
        sql = module.build_batch_query(queries)
        self.assertIn("SELECT '__OLIST_FEED_a__';", sql)
        self.assertIn('SELECT 1;', sql)
        self.assertIn("SELECT '__OLIST_FEED_b__';", sql)


if __name__ == '__main__':
    unittest.main()
