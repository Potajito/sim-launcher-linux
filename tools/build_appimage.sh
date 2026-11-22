#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
python=${PYTHON:-python3}
work="$root/build/appimage"
venv="$root/build/appimage-venv"
output="$root/dist/Sim_Launcher-x86_64.AppImage"
version=1.9.1
checksum=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0

[[ $(uname -m) == x86_64 ]] || { echo 'Only x86_64 builds are supported.' >&2; exit 1; }
"$python" -c 'import sys; assert sys.version_info[:2] == (3, 13), "Python 3.13 is required"'
mkdir -p "$root/build" "$root/dist"
if [[ ! -x "$venv/bin/python" ]]; then
    "$python" -m venv "$venv"
fi
"$venv/bin/python" -c 'import sys; assert sys.version_info[:2] == (3, 13), "Build venv must use Python 3.13"'
"$venv/bin/python" -m pip install 'PySide6==6.9.3' 'pyinstaller==6.16.0' "$root"

# Keep downloaded tools and build products under the ignored build directory.
appimagetool=${APPIMAGETOOL:-"$root/build/appimagetool-$version-x86_64.AppImage"}
if [[ -z ${APPIMAGETOOL:-} ]]; then
    if [[ ! -f "$appimagetool" ]]; then
        curl -fL --retry 3 -o "$appimagetool.tmp" "https://github.com/AppImage/appimagetool/releases/download/$version/appimagetool-x86_64.AppImage"
        mv "$appimagetool.tmp" "$appimagetool"
    fi
    echo "$checksum  $appimagetool" | sha256sum -c -
    chmod +x "$appimagetool"
fi
[[ -x "$appimagetool" ]] || { echo "appimagetool is not executable: $appimagetool" >&2; exit 1; }

mkdir -p "$work"
"$venv/bin/python" -m PyInstaller --noconfirm --clean --onedir --name sim-launcher \
    --distpath "$work/pyinstaller-dist" --workpath "$work/pyinstaller-work" --specpath "$work" \
    --paths "$root/src" --add-data "$root/src/sim_launcher/qml:sim_launcher/qml" \
    --runtime-hook "$root/packaging/appimage/restore_library_path.py" \
    "$root/packaging/appimage/launcher.py"
appdir="$work/SimLauncher.AppDir"
rm -rf -- "$appdir"
mkdir -p "$appdir/usr/bin"
cp -a "$work/pyinstaller-dist/sim-launcher/." "$appdir/usr/bin/"
cp "$root/packaging/appimage/sim-launcher.desktop" "$root/packaging/appimage/sim-launcher.svg" "$appdir/"
cat > "$appdir/AppRun" <<'APPRUN'
#!/usr/bin/env bash
set -e
here=$(cd -- "$(dirname -- "$0")" && pwd)
exec "$here/usr/bin/sim-launcher" "$@"
APPRUN
chmod +x "$appdir/AppRun"
rm -f "$output"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$appimagetool" "$appdir" "$output"
chmod +x "$output"
printf '\nAppImage: %s\n' "$output"
