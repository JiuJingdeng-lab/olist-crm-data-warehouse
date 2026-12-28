import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest

path = Path(__file__).resolve().parents[1] / 'scripts' / 'run_dashboard_workflow.py'
spec = importlib.util.spec_from_file_location('run_dashboard_workflow', path)
workflow = importlib.util.module_from_spec(spec)
spec.loader.exec_module(workflow)


class DashboardWorkflowTests(unittest.TestCase):
    def test_logs_success_and_preserves_exit_status(self):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / 'workflow.log'
            result = subprocess.CompletedProcess(['export'], 0, stdout='done\n', stderr='')
            code = workflow.run_workflow(log, runner=lambda *a, **k: result)
            self.assertEqual(code, 0)
            self.assertIn('SUCCESS', log.read_text(encoding='utf-8'))

    def test_logs_failure_and_does_not_report_success(self):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / 'workflow.log'
            result = subprocess.CompletedProcess(['export'], 1, stdout='', stderr='unavailable')
            code = workflow.run_workflow(log, runner=lambda *a, **k: result)
            self.assertNotEqual(code, 0)
            contents = log.read_text(encoding='utf-8')
            self.assertIn('FAILURE', contents)
            self.assertNotIn('SUCCESS', contents)


if __name__ == '__main__':
    unittest.main()
