"""Fixtures shared by tests that inspect AppImage files."""
from pathlib import Path
import struct


def make_appimage(path: Path, update_info: str | None = None) -> Path:
    """Write a tiny ELF fixture with the AppImage marker and .upd_info section."""
    ident = bytearray(b"\x7fELF\x02\x01\x01" + b"\0" * 9)
    ident[8:11] = b"AI\x02"
    strings = b"\0.shstrtab\0.upd_info\0"
    info = (update_info or "").encode() + b"\0"
    names_offset = 64
    info_offset = names_offset + len(strings)
    section_offset = info_offset + len(info)
    header = struct.pack(
        "<HHIQQQIHHHHHH",
        2, 62, 1, 0, 0, section_offset, 0, 64, 0, 0, 64, 3, 1,
    )
    empty_section = b"\0" * 64
    names_section = struct.pack(
        "<IIQQQQIIQQ", 1, 3, 0, 0, names_offset, len(strings), 0, 0, 1, 0,
    )
    info_section = struct.pack(
        "<IIQQQQIIQQ", 11, 1, 0, 0, info_offset, len(info), 0, 0, 1, 0,
    )
    path.write_bytes(bytes(ident) + header + strings + info + empty_section + names_section + info_section)
    path.chmod(0o600)
    return path
