# Sim Launcher for Linux

A planned desktop launcher for starting a simulator and its supporting software with as little repeated setup as possible. A launch profile describes the simulator, companion apps, startup order, environment and wrappers.

The repository contains a headless direct-command orchestration core and an experimental Steam handoff implementation. An initial desktop editor can configure one Steam profile and fill an iRacing template; launching and setup guidance are still under development. See [core usage and limits](docs/orchestration-core.md) and [Steam integration status](docs/steam-integration.md).

- [Desktop profile editor](docs/desktop-ui.md)
- [Product scope and user experience](docs/product.md)
- [Technical architecture and Steam integration](docs/architecture.md)
- [iRacing reference setup](docs/iracing-reference.md)
- [Build plan and acceptance checks](docs/build-plan.md)

Milestone 0 supports a conditional start on Steam integration; see the [baseline and handoff evidence](docs/evidence/2026-11-21-steam-handoff.md). Milestone 2 has a broker, bridge and handoff adapter under development; game lifetime tracking and live validation of this implementation remain open.

The first target is a repeatable iRacing session on the existing Linux setup, then a foundation for other simulators. The proposed stack is Python 3.13 and PySide6 with Qt Widgets; the first technical milestone must validate Steam and wrapper behavior before that design is treated as proven.

Development instructions, including the Distrobox environment, are in [AGENTS.md](AGENTS.md).

## AppImage

On x86_64 Linux, build the desktop AppImage with Python 3.13, its shared library and `venv` module, `curl`, and `sha256sum` installed (on Debian 13: `python3-venv` and `libpython3.13`):

```sh
./tools/build_appimage.sh
./dist/Sim_Launcher-x86_64.AppImage
```

For the provided Debian 13 Distrobox, run `distrobox enter lapr-debian13 -- bash -lc 'cd /path/to/sim-launcher-linux && ./tools/build_appimage.sh'`. The build creates an isolated environment under `build/`, installs pinned PySide6 and PyInstaller versions, and downloads a checksum-verified appimagetool. Set `PYTHON` to a Python 3.13 executable or `APPIMAGETOOL` to an existing executable if needed. The image is built against the build system's libraries, so compatibility with older Linux distributions is not guaranteed. If FUSE is unavailable, run the image with `--appimage-extract-and-run`.

The AppImage packages the desktop launcher; Steam still needs the separately installed, stable host bridge described in [Steam integration](docs/steam-integration.md). Moving or removing the image does not install or update that bridge. AppImage packaging has not itself established live Steam, device, or simulator compatibility.

Pushes to `main` also build and smoke-test the AppImage in GitHub Actions, then publish a versioned GitHub release (starting at `0.1`, bumping by `0.1` per merge/release unless explicitly overridden).
