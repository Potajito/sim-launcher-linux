"""Asynchronous direct-command session runner; no Steam or UI dependency."""

from __future__ import annotations

import asyncio
from collections import deque
from dataclasses import dataclass
import os
from pathlib import Path
import shutil
import signal
import subprocess

from .desktop_entry import parse_desktop_entry
from .profile import Command, Profile, Readiness, Step, validate_profile


def _get_process_descendants(root_pid: int) -> list[int]:
    """Recursively find all descendant PIDs of a process using /proc."""
    descendants: list[int] = []
    to_scan = [root_pid]
    scanned = set()
    while to_scan:
        curr = to_scan.pop()
        if curr in scanned:
            continue
        scanned.add(curr)
        task_dir = Path(f"/proc/{curr}/task")
        if not task_dir.is_dir():
            continue
        try:
            for t in task_dir.iterdir():
                children_file = t / "children"
                if children_file.is_file():
                    for c in children_file.read_text().split():
                        try:
                            c_int = int(c)
                            if c_int not in descendants and c_int != root_pid:
                                descendants.append(c_int)
                                to_scan.append(c_int)
                        except ValueError:
                            pass
        except (OSError, ValueError):
            pass
    return descendants


def _detect_wineprefix(process_pid: int, command_cwd: str | None, env: dict[str, str | None]) -> str | None:
    """Detect wineprefix from environment, cwd path, or process environ."""
    if env.get("WINEPREFIX"):
        return str(env["WINEPREFIX"])
    if command_cwd:
        p = Path(command_cwd)
        for parent in [p, *p.parents]:
            if parent.name == "drive_c":
                return str(parent.parent)
    try:
        environ_file = Path(f"/proc/{process_pid}/environ")
        if environ_file.is_file():
            for entry in environ_file.read_bytes().split(b"\x00"):
                if entry.startswith(b"WINEPREFIX="):
                    val = entry.split(b"=", 1)[1].decode(errors="replace")
                    if val:
                        return val
    except Exception:
        pass
    return None


def _stop_wineprefix(prefix: str, executable: str | None = None) -> None:
    """Clean up wine processes for a companion's wineprefix if wineserver is active."""
    candidates = []
    if executable:
        candidates.append(Path(executable).parent / "wineserver")
    candidates.extend([
        Path(prefix) / "bin" / "wineserver",
        Path(prefix).parent / "bin" / "wineserver",
        Path("/var/home/pablo/linux-simracing-utils/bin/wineserver"),
    ])
    wineserver_bin = None
    for cand in candidates:
        if cand.is_file() and os.access(cand, os.X_OK):
            wineserver_bin = str(cand)
            break
    if not wineserver_bin:
        wineserver_bin = shutil.which("wineserver")

    if wineserver_bin:
        try:
            env = os.environ.copy()
            env["WINEPREFIX"] = prefix
            subprocess.run(
                [wineserver_bin, "-k"],
                env=env,
                timeout=2.0,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception:
            pass


class SessionCancelled(Exception):
    pass


class StepFailure(Exception):
    pass


@dataclass
class StepResult:
    name: str
    state: str
    detail: str = ""


class Session:
    """One-shot session. Call cancel() and await run() before closing its owner.

    Only direct child processes explicitly configured for cleanup are signalled.
    On a hard crash no cleanup is attempted; surviving children are not adopted.
    """

    def __init__(self, profile: Profile, *, terminate_timeout: float = 2.0):
        validate_profile(profile)
        if terminate_timeout <= 0:
            raise ValueError("terminate_timeout must be positive")
        self.profile = profile
        self.terminate_timeout = terminate_timeout
        self.state = "idle"
        self.history = [self.state]
        self.results: list[StepResult] = []
        self.diagnostics: deque[str] = deque(maxlen=100)
        self._cancel = asyncio.Event()
        self._owned: list[tuple[asyncio.subprocess.Process, bool]] = []
        self._owned_meta: dict[int, dict[str, Any]] = {}
        self._used = False

    def cancel(self) -> None:
        self._cancel.set()

    def _state(self, state: str) -> None:
        self.state = state
        self.history.append(state)

    async def _wait(self, awaitable):
        task = asyncio.ensure_future(awaitable)
        cancelled = asyncio.create_task(self._cancel.wait())
        try:
            done, _ = await asyncio.wait((task, cancelled), return_when=asyncio.FIRST_COMPLETED)
            if cancelled in done and self._cancel.is_set():
                raise SessionCancelled()
            return await task
        finally:
            for pending in (task, cancelled):
                if not pending.done():
                    pending.cancel()
            await asyncio.gather(task, cancelled, return_exceptions=True)

    async def _spawn(self, command: Command, wrappers=(), *, stop: bool):
        executable = command.executable
        cmd_args = list(command.args)
        cwd = command.cwd
        if executable.endswith(".desktop") and Path(executable).is_file():
            parsed = parse_desktop_entry(executable)
            if parsed.get("executable"):
                executable = parsed["executable"]
                cmd_args = [*parsed.get("args", []), *cmd_args]
                if not cwd and parsed.get("cwd"):
                    cwd = parsed["cwd"]

        argv = [executable, *cmd_args]
        for wrapper in reversed(wrappers):
            argv = [wrapper.executable, *wrapper.args, *argv]
        env = os.environ.copy()
        for key, value in command.env.items():
            if value is None:
                env.pop(key, None)
            else:
                env[key] = value
        if self._cancel.is_set():
            raise SessionCancelled()
        spawn_task = asyncio.create_task(asyncio.create_subprocess_exec(
            *argv, cwd=cwd, env=env,
            stdin=asyncio.subprocess.DEVNULL,
            stdout=asyncio.subprocess.DEVNULL,
            stderr=asyncio.subprocess.DEVNULL,
            start_new_session=True,
        ))
        interrupted = False
        try:
            # Do not race subprocess creation against cancellation: register every
            # spawned child before observing cancellation so ownership is retained.
            try:
                process = await asyncio.shield(spawn_task)
            except asyncio.CancelledError:
                interrupted = True
                process = await spawn_task
        except (OSError, ValueError) as exc:
            raise StepFailure(f"Could not start process: {type(exc).__name__}: {exc}") from exc
        wineprefix = _detect_wineprefix(process.pid, cwd, env)
        self._owned_meta[process.pid] = {
            "wineprefix": wineprefix,
            "executable": argv[0] if argv else None,
        }
        self._owned.append((process, stop))
        if interrupted:
            raise asyncio.CancelledError
        if self._cancel.is_set():
            raise SessionCancelled()
        return process

    async def _ready(self, process: asyncio.subprocess.Process, readiness: Readiness) -> None:
        async def check():
            loop = asyncio.get_running_loop()
            start = loop.time()
            while True:
                if process.returncode is not None:
                    raise StepFailure(f"Process exited before readiness (code {process.returncode})")
                if readiness.kind == "started":
                    return
                if readiness.kind == "path" and Path(readiness.value).exists():
                    return
                if readiness.kind == "delay" and loop.time() - start >= readiness.value:
                    return
                await asyncio.sleep(0.05)

        try:
            await self._wait(asyncio.wait_for(check(), readiness.timeout))
        except TimeoutError as exc:
            raise StepFailure(f"Readiness timed out after {readiness.timeout:g}s") from exc

    async def _step(self, step: Step) -> None:
        if self._cancel.is_set():
            raise SessionCancelled()
        if step.existing_path and Path(step.existing_path).exists():
            self.results.append(StepResult(step.name, "existing", "Presence marker already exists; not owned"))
            return
        try:
            process = await self._spawn(step.command, stop=step.stop_on_end)
            await self._ready(process, step.readiness)
        except StepFailure as exc:
            self.results.append(StepResult(step.name, "failed", str(exc)))
            self.diagnostics.append(f"{step.name}: {exc}")
            if step.required:
                raise
        else:
            self.results.append(StepResult(step.name, "ready", "Process started and ready"))

    async def _cleanup(self) -> None:
        # Terminate owned processes: signal the process group created for the spawned
        # child, any discovered descendant processes, and companion wineprefixes.
        for process, stop in reversed(self._owned):
            if not stop or process.returncode is not None:
                continue
            pid = process.pid
            meta = self._owned_meta.get(pid, {})
            wineprefix = meta.get("wineprefix")

            # Gather descendant PIDs before parent termination breaks child hierarchy
            descendants = _get_process_descendants(pid)

            # Signal the spawned process group (isolated via start_new_session)
            try:
                os.killpg(pid, signal.SIGTERM)
            except (ProcessLookupError, PermissionError):
                pass

            # Also signal the direct process handle
            try:
                process.terminate()
            except ProcessLookupError:
                pass

            # Signal any collected descendants in case they detached
            for d_pid in descendants:
                try:
                    os.kill(d_pid, signal.SIGTERM)
                except (ProcessLookupError, PermissionError):
                    pass

            try:
                await asyncio.wait_for(process.wait(), self.terminate_timeout)
            except ProcessLookupError:
                pass
            except TimeoutError:
                # Escalate to SIGKILL on timeout
                try:
                    os.killpg(pid, signal.SIGKILL)
                except (ProcessLookupError, PermissionError):
                    pass
                try:
                    process.kill()
                    await asyncio.wait_for(process.wait(), self.terminate_timeout)
                except ProcessLookupError:
                    pass
                except TimeoutError:
                    self.diagnostics.append(f"Process {pid} did not exit after termination and kill")

            # Ensure all descendants are dead
            for d_pid in descendants:
                try:
                    os.kill(d_pid, 0)
                    os.kill(d_pid, signal.SIGKILL)
                except (ProcessLookupError, PermissionError):
                    pass

            # If a dedicated companion wineprefix was detected, clean up wineserver
            if wineprefix:
                _stop_wineprefix(wineprefix, meta.get("executable"))

    async def _after_step(self, step: Step, simulator: asyncio.subprocess.Process) -> None:
        step_task = asyncio.create_task(self._step(step))
        exit_task = asyncio.create_task(simulator.wait())
        try:
            done, _ = await asyncio.wait((step_task, exit_task), return_when=asyncio.FIRST_COMPLETED)
            if exit_task in done:
                raise StepFailure(f"Simulator exited during startup (code {simulator.returncode})")
            await step_task
        finally:
            for task in (step_task, exit_task):
                if not task.done():
                    task.cancel()
            await asyncio.gather(step_task, exit_task, return_exceptions=True)

    async def run(self) -> str:
        if self._used:
            raise RuntimeError("Session instances can only run once")
        self._used = True
        outcome = "finished"
        try:
            self._state("preflight")
            if self._cancel.is_set():
                raise SessionCancelled()
            self._state("starting")
            for step in self.profile.before:
                await self._step(step)
            simulator = await self._spawn(self.profile.simulator, self.profile.wrappers,
                                          stop=self.profile.simulator_stop_on_end)
            self.results.append(StepResult("simulator", "started"))
            for step in self.profile.after:
                await self._after_step(step, simulator)
            self._state("running")
            code = await self._wait(simulator.wait())
            if code:
                raise StepFailure(f"Simulator exited with code {code}")
        except SessionCancelled:
            outcome = "cancelled"
        except StepFailure as exc:
            self.diagnostics.append(str(exc))
            outcome = "failed"
        except asyncio.CancelledError:
            # External task cancellation is supported, but callers should use
            # cancel() and await run() for an observable final state.
            outcome = "cancelled"
            raise
        except Exception:
            outcome = "failed"
            raise
        finally:
            self._state("stopping")
            await self._cleanup()
            self._state(outcome)
        return outcome
