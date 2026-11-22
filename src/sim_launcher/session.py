"""Asynchronous direct-command session runner; no Steam or UI dependency."""

from __future__ import annotations

import asyncio
from collections import deque
from dataclasses import dataclass
import os
from pathlib import Path

from .desktop_entry import parse_desktop_entry
from .profile import Command, Profile, Readiness, Step, validate_profile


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
            self.results.append(StepResult(step.name, "ready"))

    async def _cleanup(self) -> None:
        # Signal only the exact direct children that this session spawned and the
        # profile explicitly opted into stopping. Never signal a process group.
        for process, stop in reversed(self._owned):
            if not stop or process.returncode is not None:
                continue
            try:
                process.terminate()
                await asyncio.wait_for(process.wait(), self.terminate_timeout)
            except ProcessLookupError:
                pass
            except TimeoutError:
                try:
                    process.kill()
                    await asyncio.wait_for(process.wait(), self.terminate_timeout)
                except ProcessLookupError:
                    pass
                except TimeoutError:
                    self.diagnostics.append("A child did not exit after termination and kill")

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
