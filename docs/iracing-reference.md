# iRacing reference setup

## Current user-provided Steam launch options

```text
RADV_PERFMODE=high DXVK_ASYNC=1 PROTON_LOG=1 WINEDEBUG=+timestamp,fixme-all LD_PRELOAD="" bwrap --dev-bind / / --ro-bind "/home/pablo/.config/lapzero/hosts" /etc/hosts -- /home/pablo/.local/bin/irffb-proton %command%
```

The current manual workflow also starts SimHub, TinyPedal and irFFB GUI. Local desktop entries and running processes were inventoried in [milestone 0 evidence](evidence/2026-11-21-steam-handoff.md); the user identified `/var/mnt/crucial/tinypedal-linux/dist/TinyPedal-2.53.2-x86_64.AppImage` as their TinyPedal command. The user wants the simulator started last, with companion order otherwise unimportant, and the companions closed after iRacing exits. Actual readiness and process ownership remain to be confirmed before implementing the example profile.

## Intended profile

- Steam target: iRacing, app ID `266410` verified in the local manifest and running Steam launch.
- Companion apps: configurable commands for SimHub, TinyPedal and irFFB GUI, with explicit startup and cleanup policies.
- Readiness: where needed, wait for `irFFB Virtual Wheel` to appear before the wrapper resolves devices. Determine whether GUI startup itself is enough and what to do on timeout.
- Simulator environment: preserve `RADV_PERFMODE=high`, `DXVK_ASYNC=1`, `PROTON_LOG=1`, `WINEDEBUG=+timestamp,fixme-all`, and an **empty** `LD_PRELOAD` for the baseline test. Later validate which settings are actually necessary. Proton logging is diagnostic and may produce sizable logs; [Valve documents its behavior](https://github.com/ValveSoftware/Proton).
- Ordered simulator wrappers, outermost first: `bwrap --dev-bind / / --ro-bind <user-selected-hosts-file> /etc/hosts --`, then `<path-to-irffb-proton>`, then Steam's provided command. These are argument arrays; displayed paths above are examples for this machine, not portable defaults.

The locally inspected `/home/pablo/.local/bin/irffb-proton` discovers input devices and can use bubblewrap to mask physical devices before executing the command passed to it. Its behavior and optional dependencies must be checked against the installed version at launch time; simply starting it separately would not wrap the game. The outer hosts bind and the wrapper's own device isolation may be nested, so test their interaction rather than assuming it works in every Steam runtime.

## Live proof

Compare the existing known-working launch with the bridge profile using the same Steam/Proton version and settings. Check that the hosts mapping reaches the intended process, the virtual wheel is present, physical-device masking and force feedback behave as intended, and any telemetry bridge and companion apps work. Confirm the Steam UI and race-session transitions and cleanup behavior. Record what was observed and any untested hardware or race conditions. Do not claim equivalence from process startup alone.

The installed `irffb-proton` script currently initializes its winecarte auto-chain toggle to disabled despite its help text. A separate winehub process was observed; see the [baseline evidence](evidence/2026-11-21-steam-handoff.md). Do not assume either process proves live telemetry.
