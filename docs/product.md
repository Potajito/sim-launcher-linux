# Product scope

## Goal

Launch a simulator and its supporting applications from one profile, with minimal interaction after setup. A user should be able to say which apps to run, which wrapper should surround the simulator, and in what order things should happen, without maintaining a long Steam launch-options line.

## Main flow

1. Create a profile and select a simulator launch method, initially Steam or a direct Linux command.
2. Add companion apps, such as SimHub, TinyPedal and irFFB GUI, using their existing launch commands. Set startup order, readiness and shutdown behavior as needed.
3. Configure optional environment variables and ordered wrappers for the simulator. The iRacing setup can be a template, with user-specific paths selected by the user.
4. For a Steam profile requiring a wrapper, follow guided one-time bridge setup. Preview the setting to copy into Steam and verify the connection on a launch; do not silently alter Steam configuration.
5. Select the profile and press Launch. Show progress and actionable errors. Required startup failures stop the launch; optional failures can be reported while continuing.
6. On session end or cancellation, apply the configured cleanup policy to apps started by this session. Leave pre-existing apps alone.

A game launched directly from Steam starts the companion chain when exactly one valid saved profile matches the Steam app ID. If no profile matches, the match is ambiguous, or profile data is invalid, the bridge uses the configured fallback or passes the command through.

## First release

- Create, edit, duplicate and delete profiles; validate paths and settings before launch.
- Launch a Steam title or a direct command, with configured executable, arguments, working directory and environment.
- Start companion apps before or after the simulator. Support native commands and existing Wine/script launch commands without assuming how an app is installed.
- Optionally import companion AppImages to a stable path and check configured GitHub releases for updates.
- Model ordered wrappers and environment separately, with a readable effective-configuration preview. Provide an explicitly advanced shell-command escape hatch if needed.
- Wait for process start, file/device presence or a configurable delay, with a timeout and required/optional policy. Process start is not proof an application is ready.
- Display session and step state, logs, cancellation and a stop action. Detect and avoid taking ownership of an already-running companion where possible; if ownership cannot be established, do not terminate it automatically.
- Preflight configured executables, paths and prerequisites, including bubblewrap and the irFFB virtual wheel when required.
- Preserve user data and Steam settings. Do not require root or silently modify system files.

## Later

Discover installed games and apps; add simulator-specific templates, telemetry and application-specific readiness; tray and controller-friendly controls; more launcher and Wine-manager integrations; reviewed profile import/export. Explore zero-handoff Steam integration only after it passes the same reliability checks as the bridge.

## Decisions still to validate

- How Steam session lifetime can be detected reliably for iRacing's UI and race processes, including transitions between them.
- What constitutes readiness for the companions: the user wants SimHub, TinyPedal and irFFB started before iRacing, in no particular order, and closed after the session. Automatically stop only processes the launcher can establish it owns.
- Whether iRacing or companion apps need more than one Wine/Proton context, and how their existing launch commands handle it.
- Which current environment settings are necessary, and whether the hosts bind is still required. Preserve them initially; do not silently optimize them away.
- Whether a zero-Steam-option approach can work with Steam already running without relying on fragile internal behavior.
