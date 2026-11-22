#!/usr/bin/env python3
"""CLI entry point to determine the next release version for Sim Launcher."""

import sys
from pathlib import Path

# Ensure src is in python path
root = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(root / "src"))

from sim_launcher.versioning import main

if __name__ == "__main__":
    main()
