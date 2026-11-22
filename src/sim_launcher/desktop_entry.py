"""Parser and utilities for XDG Desktop Entry (.desktop) files."""

from __future__ import annotations

from pathlib import Path
import re
import shlex
from typing import Any


def parse_desktop_entry(path_or_file: str | Path) -> dict[str, Any]:
    """Parse an XDG .desktop file and extract its core execution metadata.

    Returns a dict with:
      - name: Human-readable name from Name=
      - executable: Primary executable command from Exec=
      - args: List of default arguments from Exec= (field codes like %u, %F stripped)
      - cwd: Working directory from Path= (or empty string)
      - terminal: Boolean whether Terminal=true
      - icon: Icon identifier or path from Icon=
    """
    result: dict[str, Any] = {
        "name": "",
        "executable": "",
        "args": [],
        "cwd": "",
        "terminal": False,
        "icon": "",
    }

    path = Path(path_or_file).expanduser()
    if not path.is_file():
        return result

    try:
        content = path.read_text(encoding="utf-8", errors="replace")
    except Exception:
        return result

    in_desktop_entry = False
    exec_line = ""

    for line in content.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            # We only parse the main [Desktop Entry] section
            in_desktop_entry = (line == "[Desktop Entry]")
            continue
        if not in_desktop_entry or "=" not in line:
            continue

        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip()

        if key == "Name" and not result["name"]:
            result["name"] = val
        elif key == "Exec" and not exec_line:
            exec_line = val
        elif key == "Path" and not result["cwd"]:
            result["cwd"] = val
        elif key == "Terminal":
            result["terminal"] = val.lower() in ("true", "1", "yes")
        elif key == "Icon" and not result["icon"]:
            result["icon"] = val

    if exec_line:
        try:
            tokens = shlex.split(exec_line)
        except Exception:
            tokens = exec_line.split()

        # Remove field codes defined by Desktop Entry Specification:
        # %f, %F, %u, %U, %d, %D, %n, %N, %i, %c, %k, %v, %m
        cleaned = [t for t in tokens if not re.match(r"^%[a-zA-Z]$", t)]
        if cleaned:
            result["executable"] = cleaned[0]
            result["args"] = cleaned[1:]

    if not result["name"]:
        result["name"] = path.stem

    return result
