"""Contract checks for the disposable proof, independent of Steam."""
import json
import os
from pathlib import Path
import subprocess
import sys

BRIDGE = Path(__file__).resolve().parents[1] / 'experiments/steam-handoff/bridge.py'
PROBE = '''import json, os, sys
print(json.dumps({'args': sys.argv[1:], 'empty': os.getenv('EMPTY'), 'unset': os.getenv('REMOVE')}))'''


def run(*args, env=None):
    return subprocess.run([sys.executable, str(BRIDGE), *args], text=True, capture_output=True, env=env)


def test_passthrough_preserves_arguments_and_environment():
    env = dict(os.environ, EMPTY='', REMOVE='present')
    result = run('--', sys.executable, '-c', PROBE, 'space here', '$x;"', '', env=env)
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout) == {'args': ['space here', '$x;"', ''], 'empty': '', 'unset': 'present'}


def test_profile_environment_and_order(tmp_path):
    wrapper = tmp_path / 'wrapper.py'
    wrapper.write_text('import os,sys\nos.write(2, (sys.argv[1] + "\\n").encode())\nos.execvp(sys.argv[2], sys.argv[2:])\n')
    profile = tmp_path / 'profile.json'
    profile.write_text(json.dumps({'environment': {'EMPTY': '', 'REMOVE': None}, 'wrappers': [[sys.executable, str(wrapper), 'outer'], [sys.executable, str(wrapper), 'inner']]}))
    result = run('--profile', str(profile), '--', sys.executable, '-c', PROBE, 'a b', env=dict(os.environ, REMOVE='present'))
    assert result.returncode == 0, result.stderr
    assert result.stderr.splitlines() == ['outer', 'inner']
    assert json.loads(result.stdout) == {'args': ['a b'], 'empty': '', 'unset': None}


def test_report_is_private_and_not_overwritten(tmp_path):
    report = tmp_path / 'report.json'
    args = ('--report', str(report), '--', sys.executable, '-c', 'pass')
    result = run(*args, env=dict(os.environ, SteamAppId='123'))
    assert result.returncode == 0, result.stderr
    assert json.loads(report.read_text())['steam_app_id'] == '123'
    assert report.stat().st_mode & 0o777 == 0o600
    assert run(*args).returncode != 0


def test_steam_argument_probe_preserves_arguments_and_exits_without_game(tmp_path):
    probe = BRIDGE.with_name('argv_probe.py')
    output = tmp_path / 'args.json'
    result = subprocess.run([sys.executable, str(probe), str(output), 'with spaces', '$HOME;"', '', '/nonexistent/game'], env=dict(os.environ, SteamAppId='266410'), capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    assert json.loads(output.read_text()) == {'args': ['with spaces', '$HOME;"', '', '/nonexistent/game'], 'steam_app_id': '266410'}
    assert output.stat().st_mode & 0o777 == 0o600
