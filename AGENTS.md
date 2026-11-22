# Project instructions

## Luna worker delegation

- When the user requests `luna_worker`, delegate a useful, bounded part of the task to that custom agent if it is available and higher-priority instructions allow delegation.
- Give the worker relevant context and clear file ownership. The lead remains responsible for coordinating shared edits, verifying the result, and completing the overall task.
- If the requested custom agent is unavailable, explain that limitation instead of claiming that a differently configured worker is Luna.

## AppImage release automation

- A push to `main` builds the x86_64 AppImage and publishes a GitHub release for that commit. Keep the workflow's asset path aligned with `tools/build_appimage.sh`.
- The workflow uses the repository's `GITHUB_TOKEN` with `contents: write`; do not add long-lived credentials. Releases use commit-specific tags so builds remain traceable.

## Purpose and scope

This project is a Linux desktop launcher for starting a simulator and its companion applications with minimal repeated interaction. Read [README.md](README.md), [docs/product.md](docs/product.md), [docs/architecture.md](docs/architecture.md), [docs/iracing-reference.md](docs/iracing-reference.md) and [docs/build-plan.md](docs/build-plan.md) before undertaking relevant implementation work. These documents describe the planned design, not existing functionality or proven behavior. Keep them current when decisions or verified behavior change.

Prioritize the first working iRacing profile and the milestones in the build plan. Keep the architecture reusable for other simulators without prematurely building a plugin framework. Preserve the user's existing Steam, simulator, device and companion-app settings; do not silently overwrite launch options or modify unrelated system configuration.

## Development environment

- Target **Python 3.13**. Write and test code and select dependencies compatible with Python 3.13; do not depend on newer Python syntax or APIs.
- Use the `lapr-debian13` Distrobox for builds and development when useful. The user referred to it as `lapr-debia13`; the locally listed container is `lapr-debian13`.
- The container's `python3` reported Python 3.13.5 when checked. Verify the interpreter and dependencies before builds or tests.
- Proposed UI stack: PySide6 and Qt Widgets, with core orchestration independent of UI widgets. Choose a PySide6 release that supports Python 3.13.
- Run relevant checks in a Python 3.13 environment and report their results. Distinguish automated checks from tests using real Steam, Proton, simulators, devices and companion apps.

## Implementation principles

- Prove the Steam handoff and wrapper ordering on the target setup before treating them as reliable. A Steam launch request is not proof that a game has started or exited.
- Preserve executable arguments as argument lists and distinguish an empty environment value from an unset one. Make shell execution an explicit advanced choice.
- Keep paths and machine-specific settings configurable; do not hard-code a user's home directory. Avoid logging secrets.
- Handle failures, readiness, timeouts, cancellation and cleanup explicitly. Only automatically stop processes the launcher can establish it owns and that the user configured it to stop; leave Steam and pre-existing apps alone.
- Provide a safe Steam bridge pass-through when no valid launch request exists. Protect against stale requests and document any limits identified during testing.
- Make focused changes, add meaningful tests for behavior and run checks appropriate to the work. Do not claim live device or gameplay verification without performing it.
