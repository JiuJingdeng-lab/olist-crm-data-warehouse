"""Run a non-interactive export of existing Hive snapshots and record its result."""
import subprocess
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOG = ROOT / 'logs' / 'dashboard-workflow.log'


def run_workflow(log_path=LOG, runner=subprocess.run):
    log_path.parent.mkdir(parents=True, exist_ok=True)
    now = datetime.now().astimezone().isoformat(timespec='seconds')
    try:
        result = runner([sys.executable, str(ROOT / 'scripts' / 'export_dashboard.py')],
                        cwd=ROOT, capture_output=True, text=True, encoding='utf-8',
                        errors='replace', timeout=900)
        code = result.returncode
        detail = (result.stdout or '') + (result.stderr or '')
    except (OSError, subprocess.TimeoutExpired) as exc:
        code, detail = 1, f'{type(exc).__name__}: {exc}'
    outcome = 'SUCCESS' if code == 0 else 'FAILURE'
    with log_path.open('a', encoding='utf-8') as log:
        log.write(f'[{now}] {outcome} exit={code}\n{detail}\n')
    print(f'{outcome}: {log_path}')
    return code


if __name__ == '__main__':
    sys.exit(run_workflow())
