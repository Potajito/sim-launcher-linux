import os
from pathlib import Path
import struct

import pytest

from sim_launcher import appimage_manager as manager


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


def github_release(*, name="irFFB-0.2-x86_64.AppImage", asset_id=22, tag="v0.2", digest=None):
    asset = {
        "id": asset_id,
        "name": name,
        "browser_download_url": f"https://github.com/owner/repo/releases/download/{tag}/{name}",
        "size": 123,
    }
    if digest:
        asset["digest"] = digest
    return {"tag_name": tag, "published_at": "2026-11-26T00:00:00Z", "assets": [asset]}


def test_inspect_embedded_github_update_and_architecture(tmp_path):
    path = make_appimage(
        tmp_path / "irFFB-0.1-x86_64.AppImage",
        "gh-releases-zsync|owner|repo|latest|irFFB-*-x86_64.AppImage.zsync",
    )

    result = manager.inspect_appimage(path)

    assert result.architecture == "x86_64"
    assert result.embedded_github == manager.GithubUpdateConfig(
        "owner/repo", "irFFB-*-x86_64.AppImage", False, "latest"
    )


def test_rejects_plain_elf_without_appimage_marker(tmp_path):
    path = make_appimage(tmp_path / "plain.AppImage")
    contents = bytearray(path.read_bytes())
    contents[8:11] = b"\0\0\0"
    path.write_bytes(contents)

    with pytest.raises(manager.AppImageError, match="AppImage format marker"):
        manager.inspect_appimage(path)


def test_import_uses_stable_name_and_creates_empty_source_marker(tmp_path):
    source = make_appimage(tmp_path / "irFFB-0.1-x86_64.AppImage")
    managed_dir = tmp_path / "managed"

    target = manager.install_managed_appimage(source, "irFFB", managed_dir)

    assert target == managed_dir / "irFFB.AppImage"
    assert target.read_bytes() == source.read_bytes()
    assert os.access(target, os.X_OK)
    assert manager.is_managed_appimage(target)
    assert manager.load_github_config(target) is None
    assert manager._marker_path(target).exists()
    with pytest.raises(FileExistsError):
        manager.install_managed_appimage(source, "irFFB", managed_dir)


def test_import_does_not_replace_target_created_after_precheck(tmp_path, monkeypatch):
    source = make_appimage(tmp_path / "irFFB-0.1-x86_64.AppImage")
    managed_dir = tmp_path / "managed"
    real_link = os.link

    def race_create(source_path, target_path):
        Path(target_path).write_text("racing file")
        return real_link(source_path, target_path)

    monkeypatch.setattr(manager.os, "link", race_create)

    with pytest.raises(FileExistsError):
        manager.install_managed_appimage(source, "irFFB", managed_dir)
    assert (managed_dir / "irFFB.AppImage").read_text() == "racing file"


def test_save_and_load_manual_github_config(tmp_path):
    source = make_appimage(tmp_path / "irFFB-0.1-x86_64.AppImage")
    target = manager.install_managed_appimage(source, "irFFB", tmp_path / "managed")
    config = manager.GithubUpdateConfig("owner/repo", "irFFB-*-x86_64.AppImage")

    manager.save_github_config(target, config)

    assert manager.load_github_config(target) == config


def test_asset_architecture_is_normalized_and_mismatch_rejected(monkeypatch):
    assert manager._asset_arch("irFFB-0.2-x86_64.AppImage") == "x86_64"
    assert manager._asset_arch("irFFB-0.2-aarch64.AppImage") == "aarch64"
    config = manager.GithubUpdateConfig("owner/repo", "irFFB-*.AppImage")
    monkeypatch.setattr(manager, "_release_data", lambda _config: [github_release(name="irFFB-0.2-aarch64.AppImage")])

    with pytest.raises(manager.AppImageError, match="no GitHub release asset"):
        manager._select_release_and_asset(config, "x86_64")


def test_architecture_glob_rejects_ambiguous_matches(monkeypatch):
    config = manager.GithubUpdateConfig("owner/repo", "irFFB-*.AppImage")
    release = github_release()
    release["assets"].append({
        "id": 23,
        "name": "irFFB-0.2-x86_64.AppImage",
        "browser_download_url": "https://github.com/owner/repo/releases/download/v0.2/other.AppImage",
        "size": 123,
    })
    monkeypatch.setattr(manager, "_release_data", lambda _config: [release])

    with pytest.raises(manager.AppImageError, match="multiple assets"):
        manager._select_release_and_asset(config, "x86_64")


def test_check_reports_unknown_initial_version_then_recognizes_digest(tmp_path, monkeypatch):
    source = make_appimage(tmp_path / "irFFB-0.1-x86_64.AppImage")
    target = manager.install_managed_appimage(source, "irFFB", tmp_path / "managed")
    config = manager.GithubUpdateConfig("owner/repo", "irFFB-*-x86_64.AppImage")
    monkeypatch.setattr(manager, "_release_data", lambda _config: [github_release()])

    first = manager.check_github_update(target, config)
    assert first.installed_match is None

    digest = manager._sha256(target)
    monkeypatch.setattr(manager, "_release_data", lambda _config: [github_release(digest=f"sha256:{digest}")])
    same = manager.check_github_update(target, config)
    assert same.installed_match is True


def test_update_is_atomic_retains_previous_and_can_roll_back(tmp_path, monkeypatch):
    source = make_appimage(tmp_path / "irFFB-0.1-x86_64.AppImage")
    target = manager.install_managed_appimage(source, "irFFB", tmp_path / "managed")
    old_bytes = target.read_bytes()
    new_image = make_appimage(tmp_path / "new.AppImage")
    new_bytes = new_image.read_bytes()
    config = manager.GithubUpdateConfig("owner/repo", "irFFB-*-x86_64.AppImage")
    release = github_release()
    candidate = manager.GithubUpdate(
        asset_id=22,
        asset_name=release["assets"][0]["name"],
        tag_name="v0.2",
        published_at=None,
        download_url=release["assets"][0]["browser_download_url"],
        size=len(new_bytes),
        digest=None,
        installed_match=None,
    )
    monkeypatch.setattr(manager, "check_github_update", lambda *_args: candidate)
    monkeypatch.setattr(manager, "is_appimage_running", lambda _path: False)

    def write_image(_url, stream, expected_size, _digest, progress=None):
        stream.write(new_bytes)
        stream.flush()
        if progress:
            progress(len(new_bytes), expected_size)

    monkeypatch.setattr(manager, "_download_asset", write_image)
    progress = []
    manager.update_managed_appimage(target, candidate, config, progress=lambda done, total: progress.append((done, total)))

    assert target.read_bytes() == new_bytes
    assert target.with_name(target.name + ".previous").read_bytes() == old_bytes
    assert progress == [(len(new_bytes), len(new_bytes))]
    assert manager._read_marker(target)["installed_asset_id"] == candidate.asset_id
    manager.rollback_managed_appimage(target)
    assert target.read_bytes() == old_bytes


def test_changed_managed_bytes_clear_old_asset_identity(tmp_path, monkeypatch):
    source = make_appimage(tmp_path / "irFFB-0.1-x86_64.AppImage")
    target = manager.install_managed_appimage(source, "irFFB", tmp_path / "managed")
    config = manager.GithubUpdateConfig("owner/repo", "irFFB-*-x86_64.AppImage")
    manager.save_github_config(target, config)
    marker = manager._read_marker(target)
    marker["installed_asset_id"] = 99
    marker["installed_tag"] = "old"
    marker["installed_sha256"] = "stale"
    manager._atomic_json(manager._marker_path(target), marker)
    monkeypatch.setattr(manager, "_release_data", lambda _config: [github_release()])

    update = manager.check_github_update(target)

    assert update.installed_match is None
    refreshed = manager._read_marker(target)
    assert refreshed["installed_asset_id"] is None
    assert refreshed["installed_tag"] is None
    assert refreshed["installed_sha256"] == manager._sha256(target)


def test_changing_github_source_clears_old_asset_identity(tmp_path):
    source = make_appimage(tmp_path / "irFFB-0.1-x86_64.AppImage")
    target = manager.install_managed_appimage(source, "irFFB", tmp_path / "managed")
    first = manager.GithubUpdateConfig("owner/repo", "irFFB-*-x86_64.AppImage")
    second = manager.GithubUpdateConfig("other/repo", "irFFB-*-x86_64.AppImage")
    manager.save_github_config(target, first)
    marker = manager._read_marker(target)
    marker["installed_asset_id"] = 77
    marker["installed_tag"] = "v-old"
    manager._atomic_json(manager._marker_path(target), marker)

    manager.save_github_config(target, second)

    refreshed = manager._read_marker(target)
    assert refreshed["installed_asset_id"] is None
    assert refreshed["installed_tag"] is None
