import json
import os
from pathlib import Path
import subprocess
import sys
import time

EXPERIMENT = Path(__file__).resolve().parents[1] / 'experiments/steam-handoff'
sys.path.insert(0, str(EXPERIMENT))
from bridge import process_start_ticks


def events(path):
    return [json.loads(line) for line in path.read_text().splitlines()]


def test_observer_tracks_exact_process_exit(tmp_path):
    target = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(30)'])
    report = tmp_path / 'report.json'
    output = tmp_path / 'events.jsonl'
    try:
        report.write_text(json.dumps({'pid': target.pid, 'start_ticks': process_start_ticks(target.pid), 'steam_app_id': '266410'}))
        observer = subprocess.Popen([sys.executable, str(EXPERIMENT / 'observe_lifetime.py'), '--report', str(report), '--output', str(output), '--timeout', '5'])
        deadline = time.monotonic() + 3
        while time.monotonic() < deadline:
            if output.exists() and any(x['event'] == 'attached' for x in events(output)):
                break
            time.sleep(0.02)
        else:
            raise AssertionError('observer did not attach')
        target.terminate()
        target.wait(timeout=2)
        assert observer.wait(timeout=3) == 0
        assert events(output)[-1]['event'] == 'bridge_process_exited'
        assert output.stat().st_mode & 0o777 == 0o600
    finally:
        if target.poll() is None:
            target.kill()
            target.wait()


def test_observer_rejects_wrong_process_start_time(tmp_path):
    report = tmp_path / 'report.json'
    output = tmp_path / 'events.jsonl'
    report.write_text(json.dumps({'pid': os.getpid(), 'start_ticks': process_start_ticks(os.getpid()) + 1, 'steam_app_id': '266410'}))
    result = subprocess.run([sys.executable, str(EXPERIMENT / 'observe_lifetime.py'), '--report', str(report), '--output', str(output), '--timeout', '2'], timeout=4)
    assert result.returncode == 2
    assert events(output)[-1]['event'] == 'uncertain'
