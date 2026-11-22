#!/usr/bin/env python3
"""Observe an experimental bridge's PID and selected iRacing process names.

The event log is diagnostic evidence only. No processes are signalled. Process
names are system-wide observations, not proof of ownership or readiness.
"""
import argparse
import json
import os
from pathlib import Path
import select
import sys
import time

from bridge import process_start_ticks


def matching_processes():
    matches = []
    for entry in Path('/proc').iterdir():
        if not entry.name.isdecimal():
            continue
        try:
            args = (entry / 'cmdline').read_bytes().split(b'\0')
            if not args:
                continue
            name = os.fsdecode(args[0]).replace('\\', '/').rsplit('/', 1)[-1].lower()
            if name == 'iracingui.exe' or name.startswith('iracingsim') and name.endswith('.exe'):
                matches.append({'pid': int(entry.name), 'name': name})
        except (OSError, ValueError):
            continue
    return sorted(matches, key=lambda item: item['pid'])


def observe(report, output, timeout, interval=1.0):
    fd = os.open(output, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, 'w', encoding='utf-8', buffering=1) as log:
        def event(kind, **fields):
            print(json.dumps({'event': kind, 'time': time.time(), **fields}), file=log, flush=True)
        event('waiting_for_bridge')
        deadline = time.monotonic() + timeout
        report_data = None
        while time.monotonic() < deadline:
            try:
                with open(report, encoding='utf-8') as stream:
                    data = json.load(stream)
                if data.get('steam_app_id') == '266410' and isinstance(data.get('pid'), int) and isinstance(data.get('start_ticks'), int):
                    report_data = data
                    break
                event('uncertain', reason='invalid report')
                return 2
            except (FileNotFoundError, json.JSONDecodeError):
                time.sleep(min(interval, max(0, deadline - time.monotonic())))
            except (OSError, ValueError, TypeError):
                event('uncertain', reason='unreadable report')
                return 2
        if report_data is None:
            event('uncertain', reason='bridge report timeout')
            return 2
        pid = report_data['pid']
        try:
            expected = report_data['start_ticks']
            if process_start_ticks(pid) != expected:
                raise ValueError('process identity changed')
            pidfd = os.pidfd_open(pid)
            if process_start_ticks(pid) != expected:
                os.close(pidfd)
                raise ValueError('process identity changed')
        except (OSError, ValueError, AttributeError, IndexError):
            event('uncertain', reason='could not attach to reported process', pid=pid)
            return 2
        try:
            event('attached', pid=pid, start_ticks=expected)
            poller = select.poll()
            poller.register(pidfd, select.POLLIN)
            previous = None
            while time.monotonic() < deadline:
                current = matching_processes()
                if current != previous:
                    event('process_snapshot', processes=current)
                    previous = current
                remaining = max(0, deadline - time.monotonic())
                if poller.poll(max(1, int(min(interval, remaining) * 1000))):
                    event('bridge_process_exited', pid=pid)
                    return 0
            event('uncertain', reason='observation timeout', pid=pid)
            return 2
        finally:
            os.close(pidfd)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--report', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--timeout', type=float, default=1800)
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error('timeout must be positive')
    sys.exit(observe(args.report, args.output, args.timeout))


if __name__ == '__main__':
    main()
