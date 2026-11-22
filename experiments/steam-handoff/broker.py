#!/usr/bin/env python3
"""One-request Unix socket experiment. Not a production security boundary."""
import argparse
import json
import math
import os
from pathlib import Path
import signal
import socket
import stat
import struct
import threading
import time

LIMIT = 65536


def read_message(conn):
    data = bytearray()
    while b'\n' not in data:
        chunk = conn.recv(min(4096, LIMIT + 1 - len(data)))
        if not chunk:
            raise ValueError('incomplete message')
        data.extend(chunk)
        if len(data) > LIMIT:
            raise ValueError('message too large')
    message, remainder = bytes(data).split(b'\n', 1)
    if remainder:
        raise ValueError('unexpected trailing data')
    return json.loads(message)


def encode_message(data):
    result = json.dumps(data, separators=(',', ':')).encode() + b'\n'
    if len(result) > LIMIT:
        raise ValueError('message too large')
    return result


class Broker:
    def __init__(self, path, app_id, profile, ttl):
        self.path = Path(path)
        parent = self.path.parent.lstat()
        if not stat.S_ISDIR(parent.st_mode) or parent.st_uid != os.getuid() or parent.st_mode & 0o077:
            raise ValueError('socket directory must be private and owned by this user')
        if not isinstance(app_id, str) or not app_id.isdecimal() or not math.isfinite(ttl) or ttl <= 0:
            raise ValueError('invalid app id or TTL')
        self.response = encode_message({'version': 1, 'status': 'claimed', 'profile': profile})
        self.app_id = app_id
        self.deadline = time.monotonic() + ttl
        self.lock = threading.Lock()
        self.state = 'pending'
        self.stop_event = threading.Event()
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            self.sock.bind(str(self.path))  # Never unlink or replace an existing path.
            os.chmod(self.path, 0o600)
            self.inode = os.lstat(self.path).st_ino
            self.sock.listen(16)
            self.sock.settimeout(0.1)
        except BaseException:
            self.sock.close()
            raise

    def cancel(self):
        with self.lock:
            if self.state == 'pending':
                self.state = 'cancelled'
                return True
            return False

    def handle(self, conn):
        with conn:
            conn.settimeout(0.5)
            try:
                pid, uid, _gid = struct.unpack('3i', conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
                request = read_message(conn)
                if uid != os.getuid() or not isinstance(request, dict):
                    return
                with self.lock:
                    if self.state == 'pending' and time.monotonic() >= self.deadline:
                        self.state = 'expired'
                    if (self.state == 'pending' and request == {'version': 1, 'app_id': self.app_id}):
                        # Claim linearizes here. Failed delivery is intentionally not retried.
                        self.state = 'claimed'
                        response = self.response
                    else:
                        response = encode_message({'version': 1, 'status': 'pass'})
                conn.sendall(response)
            except (OSError, ValueError, UnicodeError, json.JSONDecodeError):
                return

    def serve(self):
        try:
            while not self.stop_event.is_set():
                if time.monotonic() >= self.deadline:
                    with self.lock:
                        if self.state == 'pending':
                            self.state = 'expired'
                    break
                try:
                    conn, _ = self.sock.accept()
                except TimeoutError:
                    continue
                except OSError:
                    break
                threading.Thread(target=self.handle, args=(conn,), daemon=True).start()
        finally:
            self.sock.close()
            try:
                st = os.lstat(self.path)
                if stat.S_ISSOCK(st.st_mode) and st.st_ino == self.inode and st.st_uid == os.getuid():
                    self.path.unlink()
            except FileNotFoundError:
                pass

    def stop(self):
        self.cancel()
        self.stop_event.set()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--socket', required=True)
    parser.add_argument('--app-id', required=True)
    parser.add_argument('--profile', required=True)
    parser.add_argument('--ttl', type=float, default=120)
    args = parser.parse_args()
    with open(args.profile, encoding='utf-8') as f:
        profile = json.load(f)
    broker = Broker(args.socket, args.app_id, profile, args.ttl)
    signal.signal(signal.SIGTERM, lambda *_: broker.stop())
    signal.signal(signal.SIGINT, lambda *_: broker.stop())
    print('broker ready', flush=True)
    broker.serve()


if __name__ == '__main__':
    main()
