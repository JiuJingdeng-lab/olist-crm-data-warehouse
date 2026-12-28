import importlib.util
from pathlib import Path
import tempfile
import unittest

path = Path(__file__).resolve().parents[1] / 'scripts' / 'export_powerbi.py'
spec = importlib.util.spec_from_file_location('export_powerbi', path)
module = importlib.util.module_from_spec(spec)
if spec.loader:
    spec.loader.exec_module(module)

class PowerBIExportTests(unittest.TestCase):
    def test_keeps_zero_and_unknown_retention_separate(self):
        snap = {'operation': [{'month':'2018-07-01','active':10,'orders':5}, {'month':'2018-08-01','active':9,'orders':4}],
                'lifecycle': [{'month':'2018-07-01','active':10,'retained':0}, {'month':'2018-08-01','active':9,'retained':None}]}
        rows = module.operation_rows(snap)
        self.assertEqual(rows[0]['retention_base'], 10)
        self.assertEqual(rows[0]['retained'], 0)
        self.assertIsNone(rows[1]['retention_base'])
        self.assertIsNone(rows[1]['retained'])

    def test_rejects_duplicate_or_mismatched_months(self):
        op = {'operation':[{'month':'m','active':2,'orders':1}], 'lifecycle':[{'month':'m','active':3,'retained':1}]}
        with self.assertRaises(ValueError): module.operation_rows(op)
        op['lifecycle'] = [{'month':'m','active':2,'retained':1}, {'month':'m','active':2,'retained':1}]
        with self.assertRaises(ValueError): module.operation_rows(op)

    def test_crm_rows_check_counts_and_duplicate_keys(self):
        rows = [{'month':'2018-07-01','code':'organic_search','active':5,'retained':3}]
        self.assertEqual(module.crm_rows(rows), rows)
        with self.assertRaises(ValueError): module.crm_rows(rows + rows)
        with self.assertRaises(ValueError): module.crm_rows([dict(rows[0], retained=6)])

    def test_snapshot_requires_crm_retention_data(self):
        data = {'snapshots': {'2018-12-31': {k: [{}] for k in ('channels', 'sales', 'operation', 'lifecycle')}}}
        with self.assertRaises(ValueError): module.select_snapshot(data, '2018-12-31')

    def test_snapshot_requires_exact_date_and_all_inputs(self):
        with self.assertRaises(ValueError): module.select_snapshot({'snapshots':{}}, '2018-12-31')
        with self.assertRaises(ValueError): module.select_snapshot({'snapshots':{'2018-12-31':{}}}, '2018-12-31')

if __name__ == '__main__': unittest.main()
