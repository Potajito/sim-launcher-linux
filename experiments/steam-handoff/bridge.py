#!/usr/bin/env python3
"""Disposable Steam handoff experiment; not the production session bridge.

Usage: bridge.py [--profile /absolute/file.json | --socket /absolute/socket]
                 [--fallback /absolute/file.json] [--report /absolute/new.json] -- COMMAND [ARG ...]
Without a broker or when the broker rejects a claim, use the configured fallback;
without a fallback, execute COMMAND unchanged.
An ambiguous failure after sending a claim aborts this experimental launch. The JSON
contains 'environment' (string values or null to unset) and 'wrappers' (arrays
of strings, outermost first). Only use a trusted local profile.
"""
import json
import os
import socket
import sys

from broker import encode_message, read_message


def process_start_ticks(pid):
    # /proc stat's comm may contain spaces or parentheses; split after its last ')'.
    with open(f'/proc/{pid}/stat', encoding='utf-8') as stream:
        fields = stream.read().rsplit(')', 1)[1].split()
    return int(fields[19])  # field 22; fields[0] is field 3 (state)


def valid_profile(profile):
    if not isinstance(profile, dict):
        return False
    environment = profile.get('environment', {})
    wrappers = profile.get('wrappers', [])
    return (isinstance(environment, dict) and isinstance(wrappers, list)
            and all(isinstance(k, str) and k and '=' not in k and '\0' not in k
                    and (v is None or isinstance(v, str) and '\0' not in v)
                    for k, v in environment.items())
            and all(isinstance(w, list) and w and isinstance(w[0], str) and w[0]
                    and all(isinstance(x, str) and '\0' not in x for x in w) for w in wrappers))


def main(argv):
    profile = None
    report = None
    fallback = None
    socket_path = None
    while argv and argv[0] in ('--profile', '--fallback', '--report', '--socket'):
        if len(argv) < 2:
            raise ValueError('missing option path')
        if argv[0] == '--profile':
            with open(argv[1], encoding='utf-8') as stream:
                profile = json.load(stream)
        elif argv[0] == '--fallback':
            with open(argv[1], encoding='utf-8') as stream:
                fallback = json.load(stream)
            if not valid_profile(fallback):
                raise ValueError('invalid fallback profile')
        elif argv[0] == '--report':
            report = argv[1]
        else:
            socket_path = argv[1]
        argv = argv[2:]
    if not argv or argv[0] != '--' or len(argv) < 2:
        raise ValueError('expected -- followed by a command')
    command = argv[1:]
    env = os.environ.copy()
    if socket_path and profile is not None:
        raise ValueError('choose either --profile or --socket')
    if fallback is not None and not socket_path:
        raise ValueError('--fallback requires --socket')
    if socket_path:
        conn = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        with conn:
            conn.settimeout(0.5)
            try:
                conn.connect(socket_path)
            except OSError:
                # No claim was sent, so pass through the received command.
                pass
            else:
                try:
                    conn.sendall(encode_message({'version': 1, 'app_id': env.get('SteamAppId')}))
                    reply = read_message(conn)
                    if reply == {'version': 1, 'status': 'pass'}:
                        pass
                    elif (isinstance(reply, dict) and reply.get('version') == 1
                          and reply.get('status') == 'claimed' and valid_profile(reply.get('profile'))):
                        profile = reply['profile']
                    else:
                        raise ValueError('invalid broker response')
                except (OSError, ValueError, UnicodeError, json.JSONDecodeError) as error:
                    # A send failure may also mean the broker consumed the request.
                    raise RuntimeError('claim outcome uncertain; launch aborted') from error
    if profile is None:
        profile = fallback
    if profile is not None:
        if not valid_profile(profile):
            raise ValueError('invalid profile')
        environment = profile.get('environment', {})
        wrappers = profile.get('wrappers', [])
        if not isinstance(environment, dict) or not isinstance(wrappers, list):
            raise ValueError('invalid profile')
        for key, value in environment.items():
            if not isinstance(key, str) or (value is not None and not isinstance(value, str)):
                raise ValueError('environment must contain strings or null')
            if value is None:
                env.pop(key, None)
            else:
                env[key] = value
        for wrapper in reversed(wrappers):
            if not isinstance(wrapper, list) or not wrapper or not wrapper[0] or not all(isinstance(x, str) for x in wrapper):
                raise ValueError('each wrapper must be a nonempty string array')
            command = wrapper + command
    if report:
        # Exclusive creation avoids overwriting an existing file; argv can be private.
        fd = os.open(report, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, 'w', encoding='utf-8') as stream:
            json.dump({'pid': os.getpid(), 'start_ticks': process_start_ticks(os.getpid()), 'cwd': os.getcwd(),
                       'steam_app_id': os.environ.get('SteamAppId'),
                       'steam_game_id': os.environ.get('SteamGameId'),
                       'steam_command': argv[1:], 'effective_command': command,
                       'probe_marker': env.get('SIM_LAUNCHER_HANDOFF_PROBE'),
                       'selected_environment': {k: env.get(k) for k in
                           ('RADV_PERFMODE', 'DXVK_ASYNC', 'PROTON_LOG', 'WINEDEBUG', 'LD_PRELOAD')}}, stream, indent=2)
    os.execvpe(command[0], command, env)


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, TypeError, RuntimeError, json.JSONDecodeError) as error:
        print(f'handoff experiment: {error}', file=sys.stderr)
        sys.exit(1)
