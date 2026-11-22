from pathlib import Path
from sim_launcher.desktop_entry import parse_desktop_entry


def test_parse_desktop_entry_basic(tmp_path: Path):
    f = tmp_path / "crewchief.desktop"
    f.write_text("""[Desktop Entry]
Type=Application
Name=Crew Chief V4
Exec=/opt/crewchief/CrewChiefV4.exe --minimize %u
Icon=crewchief
Path=/opt/crewchief
Terminal=false
""")
    res = parse_desktop_entry(f)
    assert res["name"] == "Crew Chief V4"
    assert res["executable"] == "/opt/crewchief/CrewChiefV4.exe"
    assert res["args"] == ["--minimize"]
    assert res["cwd"] == "/opt/crewchief"
    assert res["terminal"] is False
    assert res["icon"] == "crewchief"


def test_parse_desktop_entry_flatpak(tmp_path: Path):
    f = tmp_path / "discord.desktop"
    f.write_text("""[Desktop Entry]
Name=Discord
Exec=/usr/bin/flatpak run --branch=stable --arch=x86_64 --command=discord com.discordapp.Discord @@u %U @@
Icon=com.discordapp.Discord
Type=Application
""")
    res = parse_desktop_entry(f)
    assert res["name"] == "Discord"
    assert res["executable"] == "/usr/bin/flatpak"
    assert res["args"] == ["run", "--branch=stable", "--arch=x86_64", "--command=discord", "com.discordapp.Discord", "@@u", "@@"]


def test_parse_desktop_entry_multiple_sections(tmp_path: Path):
    f = tmp_path / "app.desktop"
    f.write_text("""# Some comment
[Desktop Entry]
Name=Main App
Exec=my-app -v

[Desktop Action NewWindow]
Name=New Window
Exec=my-app --new-window
""")
    res = parse_desktop_entry(f)
    assert res["name"] == "Main App"
    assert res["executable"] == "my-app"
    assert res["args"] == ["-v"]


def test_parse_desktop_entry_nonexistent():
    res = parse_desktop_entry("/path/does/not/exist/foo.desktop")
    assert res["name"] == ""
    assert res["executable"] == ""
    assert res["args"] == []
