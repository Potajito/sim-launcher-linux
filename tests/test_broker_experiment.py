"""Exercise one-shot handoff behavior with real local sockets and subprocesses."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import threading
import time

import pytest

EXPERIMENT = Path(__file__).resolve().parents[1] / 'experiments/steam-handoff'
sys.path.insert(0, str(EXPERIMENT))
from broker import Broker, encode_message, read_message


@pytest.fixture
def running_broker(tmp_path):
    brokers = []
    def start(profile=None, ttl=10):
        path = tmp_path / f'sock{len(brokers)}'
        instance = Broker(path, '266410', profile or {'environment': {'CHECK': 'from-profile'}}, ttl)
        thread = threading.Thread(target=instance.serve)
        thread.start()
        brokers.append((instance, thread))
        return instance
    yield start
    for instance, thread in brokers:
        instance.stop()
        thread.join(2)
        assert not thread.is_alive()


def client(path, request):
    with socket.socket(socket.AF_UNIX) as conn:
        conn.settimeout(2)
        conn.connect(str(path))
        conn.sendall(encode_message(request))
        return read_message(conn)


def bridge(path, app='266410'):
    env = dict(os.environ, SteamAppId=app, CHECK='original')
    return subprocess.run([sys.executable, str(EXPERIMENT / 'bridge.py'), '--socket', str(path), '--', sys.executable, '-c', "import os;print(os.environ['CHECK'])"], env=env, text=True, capture_output=True, timeout=3)


def test_success_wrong_id_and_one_shot(running_broker):
    broker = running_broker()
    assert bridge(broker.path, '1').stdout.strip() == 'original'
    assert bridge(broker.path).stdout.strip() == 'from-profile'
    assert bridge(broker.path).stdout.strip() == 'original'
    assert broker.state == 'claimed'
    assert broker.cancel() is False


def test_concurrent_claims_have_exactly_one_winner(running_broker):
    broker = running_broker()
    barrier = threading.Barrier(12)
    def claim(_):
        barrier.wait(timeout=3)
        return client(broker.path, {'version': 1, 'app_id': '266410'})['status']
    with ThreadPoolExecutor(max_workers=12) as pool:
        results = list(pool.map(claim, range(12)))
    assert results.count('claimed') == 1
    assert results.count('pass') == 11


def test_cancel_expiry_and_unavailable_pass_through(running_broker, tmp_path):
    cancelled = running_broker()
    assert cancelled.cancel()
    assert bridge(cancelled.path).stdout.strip() == 'original'
    expired = running_broker(ttl=0.01)
    time.sleep(0.03)
    assert bridge(expired.path).stdout.strip() == 'original'
    assert expired.state == 'expired'
    assert bridge(tmp_path / 'absent').stdout.strip() == 'original'


def test_malformed_message_does_not_consume_request(running_broker):
    broker = running_broker()
    with socket.socket(socket.AF_UNIX) as conn:
        conn.connect(str(broker.path))
        conn.sendall(b'{broken}\n')
    assert bridge(broker.path).stdout.strip() == 'from-profile'


def test_invalid_claimed_profile_aborts(running_broker):
    broker = running_broker({'environment': {'BAD=KEY': 'x'}})
    result = bridge(broker.path)
    assert result.returncode != 0 and result.stdout == ''
    assert 'claim outcome uncertain' in result.stderr
    assert broker.state == 'claimed'


def test_rejects_existing_path_and_public_directory(tmp_path):
    path = tmp_path / 'existing'
    path.write_text('keep')
    with pytest.raises(OSError):
        Broker(path, '266410', {}, 1)
    assert path.read_text() == 'keep'
    public = tmp_path / 'public'
    public.mkdir(mode=0o755)
    with pytest.raises(ValueError):
        Broker(public / 'socket', '266410', {}, 1)


def test_dead_broker_passes_through(running_broker):
    broker = running_broker()
    broker.stop()
    deadline = time.monotonic() + 2
    while broker.path.exists() and time.monotonic() < deadline:
        time.sleep(0.01)
    assert bridge(broker.path).stdout.strip() == 'original'


def test_invalid_broker_reply_aborts(tmp_path):
    path = tmp_path / 'fake.sock'
    listener = socket.socket(socket.AF_UNIX)
    listener.bind(str(path))
    listener.listen(1)
    def serve():
        conn, _ = listener.accept()
        with conn:
            conn.recv(4096)
            conn.sendall(b'not-json\n')
        listener.close()
    server = threading.Thread(target=serve)
    server.start()
    try:
        result = bridge(path)
        assert result.returncode != 0 and result.stdout == ''
        assert 'claim outcome uncertain' in result.stderr
    finally:
        server.join(2)


def test_oversize_request_does_not_consume(running_broker):
    broker = running_broker()
    with socket.socket(socket.AF_UNIX) as conn:
        conn.connect(str(broker.path))
        try:
            conn.sendall(b'x' * 65537)
        except BrokenPipeError:
            pass
    assert bridge(broker.path).stdout.strip() == 'from-profile'


def test_broker_timeout_aborts(tmp_path):
    path = tmp_path / 'stall.sock'
    listener = socket.socket(socket.AF_UNIX)
    listener.bind(str(path))
    listener.listen(1)
    def serve():
        conn, _ = listener.accept()
        with conn:
            conn.recv(4096)
            time.sleep(0.8)
        listener.close()
    server = threading.Thread(target=serve)
    server.start()
    try:
        result = bridge(path)
        assert result.returncode != 0 and result.stdout == ''
        assert 'claim outcome uncertain' in result.stderr
    finally:
        server.join(2)


def test_disconnect_after_claim_does_not_start_command(tmp_path):
    path = tmp_path / 'disconnect.sock'
    listener = socket.socket(socket.AF_UNIX)
    listener.bind(str(path))
    listener.listen(1)
    received = []
    def serve():
        conn, _ = listener.accept()
        with conn:
            received.append(read_message(conn))
            # Simulate consuming the claim, then losing the reply.
        listener.close()
    server = threading.Thread(target=serve)
    server.start()
    try:
        result = bridge(path)
        assert result.returncode != 0 and result.stdout == ''
        assert 'claim outcome uncertain' in result.stderr
        assert received == [{'version': 1, 'app_id': '266410'}]
    finally:
        server.join(2)


def test_fallback_preserves_baseline_and_claim_replaces_it(tmp_path, running_broker):
    fallback = tmp_path / 'fallback.json'
    fallback.write_text(json.dumps({'environment': {'CHECK': 'baseline'}}))
    broker = running_broker()
    def run_with_fallback(path, app='266410'):
        return subprocess.run([sys.executable, str(EXPERIMENT / 'bridge.py'), '--socket', str(path), '--fallback', str(fallback), '--', sys.executable, '-c', "import os;print(os.environ['CHECK'])"], env=dict(os.environ, SteamAppId=app), text=True, capture_output=True, timeout=3)
    assert run_with_fallback(tmp_path / 'absent').stdout.strip() == 'baseline'
    assert run_with_fallback(broker.path, '1').stdout.strip() == 'baseline'
    assert run_with_fallback(broker.path).stdout.strip() == 'from-profile'
    assert run_with_fallback(broker.path).stdout.strip() == 'baseline'


def test_invalid_fallback_aborts_instead_of_dropping_baseline(tmp_path):
    fallback = tmp_path / 'fallback.json'
    fallback.write_text(json.dumps({'environment': {'BAD=KEY': 'x'}}))
    result = subprocess.run([sys.executable, str(EXPERIMENT / 'bridge.py'), '--socket', str(tmp_path / 'none'), '--fallback', str(fallback), '--', sys.executable, '-c', 'print("started")'], text=True, capture_output=True, timeout=3)
    assert result.returncode != 0 and result.stdout == ''
