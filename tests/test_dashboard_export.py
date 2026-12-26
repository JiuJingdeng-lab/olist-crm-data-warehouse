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


if __name__ == '__main__':
    unittest.main()
