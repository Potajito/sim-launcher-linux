"""Check the host-to-container AppImage build handoff."""
import os
from pathlib import Path
import subprocess

import pytest


@pytest.mark.parametrize("override,expected", [(None, "0.5"), ("2.3", "2.3")])
def test_build_passes_version_and_does_not_retry_failed_build(tmp_path, override, expected):
    repo = tmp_path / "repo"
    (repo / "tools").mkdir(parents=True)
    (repo / "tools" / "build_appimage.sh").write_text("#!/bin/sh\nexit 0\n")
    wrapper = Path(__file__).resolve().parents[1] / "build_appimage_distrobox.sh"
    (repo / "build_appimage_distrobox.sh").write_bytes(wrapper.read_bytes())
    fake_bin = tmp_path / "bin"
    fake_bin.mkdir()
    (fake_bin / "git").write_text("#!/bin/sh\nprintf 'v0.5\\n'\n")
    (fake_bin / "distrobox").write_text("#!/bin/sh\nprintf '%s\\n' \"$@\" > \"$TEST_BUILD_ARGS\"\nexit 42\n")
    (fake_bin / "podman").write_text("#!/bin/sh\ntouch \"$TEST_PODMAN_CALLED\"\n")
    for command in fake_bin.iterdir():
        command.chmod(0o755)
    env = os.environ.copy()
    env.update(PATH=f"{fake_bin}:/usr/bin:/bin", TEST_BUILD_ARGS=str(tmp_path / "args"),
               TEST_PODMAN_CALLED=str(tmp_path / "podman-called"))
    env.pop("CONTAINER_ID", None)
    if override is None:
        env.pop("SIM_LAUNCHER_BUILD_VERSION", None)
    else:
        env["SIM_LAUNCHER_BUILD_VERSION"] = override

    result = subprocess.run(["bash", str(repo / "build_appimage_distrobox.sh")], env=env, check=False)

    assert result.returncode == 42
    assert f"SIM_LAUNCHER_BUILD_VERSION={expected}" in (tmp_path / "args").read_text().splitlines()
    assert not (tmp_path / "podman-called").exists()
