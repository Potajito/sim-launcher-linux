import importlib.util
import os
from pathlib import Path
import subprocess

import pytest


spec = importlib.util.spec_from_file_location("bridge_installer", Path(__file__).resolve().parents[1] / "tools" / "install_bridge.py")
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


def fake_venv(monkeypatch, *, fail_smoke=False):
    def create(_self, path):
        (path / "bin").mkdir()
        for name in ("python", "sim-launcher-bridge"):
            executable = path / "bin" / name
            executable.write_text("placeholder")
            executable.chmod(0o700)
    monkeypatch.setattr(installer.venv.EnvBuilder, "create", create)
    monkeypatch.setattr(installer.subprocess, "run", lambda *_args, **_kwargs: None)
    def smoke(_path):
        if fail_smoke:
            raise RuntimeError("smoke failure")
    monkeypatch.setattr(installer, "_smoke", smoke)


def test_install_upgrade_and_rollback_are_atomic(tmp_path, monkeypatch):
    fake_venv(monkeypatch)
    root = tmp_path / "data"
    first = installer.install(root, tmp_path)
    assert (root / "bridge").resolve() == root / installer._link_target(first)
    second = installer.install(root, tmp_path)
    assert first != second
    assert (root / "bridge").resolve() == root / installer._link_target(second)
    assert (root / installer._link_target(first)).exists()
    installer.rollback(root, first)
    assert (root / "bridge").resolve() == root / installer._link_target(first)
    assert not (root / ".install.lock").exists()


def test_failed_upgrade_preserves_active_release(tmp_path, monkeypatch):
    fake_venv(monkeypatch)
    root = tmp_path / "data"
    first = installer.install(root, tmp_path)
    fake_venv(monkeypatch, fail_smoke=True)
    with pytest.raises(RuntimeError):
        installer.install(root, tmp_path)
    assert (root / "bridge").resolve() == root / installer._link_target(first)
    assert [p.name for p in (root / "releases").iterdir()] == [first]


@pytest.mark.parametrize("kind", ["file", "link"])
def test_refuses_unmanaged_bridge(tmp_path, monkeypatch, kind):
    fake_venv(monkeypatch)
    root = tmp_path / "data"
    root.mkdir(mode=0o700)
    link = root / "bridge"
    if kind == "file":
        link.write_text("preserve")
    else:
        link.symlink_to("some-other-app")
    with pytest.raises(FileExistsError):
        installer.install(root, tmp_path)
    assert link.is_symlink() if kind == "link" else link.read_text() == "preserve"


def test_existing_lock_and_nonprivate_root_refused(tmp_path, monkeypatch):
    fake_venv(monkeypatch)
    root = tmp_path / "data"
    root.mkdir(mode=0o700)
    (root / ".install.lock").write_text("keep")
    with pytest.raises(FileExistsError):
        installer.install(root, tmp_path)
    assert (root / ".install.lock").read_text() == "keep"
    (root / ".install.lock").unlink()
    root.chmod(0o755)
    with pytest.raises(ValueError):
        installer.install(root, tmp_path)


def test_rollback_refuses_bad_or_missing_release(tmp_path, monkeypatch):
    fake_venv(monkeypatch)
    root = tmp_path / "data"
    first = installer.install(root, tmp_path)
    for bad in ("../outside", "f" * 32):
        with pytest.raises(ValueError):
            installer.rollback(root, bad)
    assert (root / "bridge").resolve() == root / installer._link_target(first)


def test_interruption_after_switch_keeps_active_release(tmp_path, monkeypatch):
    fake_venv(monkeypatch)
    root = tmp_path / "data"
    def interrupt_after_switch(root, release_id):
        (root / "bridge").symlink_to(installer._link_target(release_id))
        raise KeyboardInterrupt()
    monkeypatch.setattr(installer, "_activate", interrupt_after_switch)
    with pytest.raises(KeyboardInterrupt):
        installer.install(root, tmp_path)
    assert (root / "bridge").resolve().exists()
