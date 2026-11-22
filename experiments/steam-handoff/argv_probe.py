#!/usr/bin/env python3
"""Write the Steam launch-option argument vector; never execute the game."""
import json
import os
import sys

if len(sys.argv) < 2:
    raise SystemExit('expected a new output path and arguments')
fd = os.open(sys.argv[1], os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
with os.fdopen(fd, 'w', encoding='utf-8') as stream:
    json.dump({'args': sys.argv[2:], 'steam_app_id': os.environ.get('SteamAppId')}, stream, indent=2)
