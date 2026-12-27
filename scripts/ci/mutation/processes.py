"""Run a command under time, memory and CPU limits, and leave none of its processes behind.

A mutant can loop for ever and allocate as it goes. ``swift test`` runs the
tests in swiftpm-testing-helper, in a process group of its own, so killing the
command's group leaves the helper running with no parent. Two of them once grew
to about 53 GB and 33 GB, and the Mac restarted soon after (#61).

So a run owns the command, every descendant of it, and every process whose
command line names a path inside the run's own temporary folder: only processes
it started, and never one matched by name. It looks at them several times a
second, kills them all when one passes a limit, when the machine runs short of
memory, or when it cannot read what they use, and does not return until none is
left. The test process also inherits a hard CPU-time limit from the system,
which ends it even when this script has been killed.
"""

from __future__ import annotations

import ctypes
import errno
import os
import re
import signal
import subprocess
import sys
import time
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from collections.abc import Sequence

POLL_SECONDS = 0.1
# A reading that takes longer than this counts as one that cannot be read.
SAMPLE_LIMIT_SECONDS = 2.0
STOP_LIMIT_SECONDS = 10.0
MINIMUM_AVAILABLE_MB = 2000
# Only names the process to report on. What a run owns never depends on it.
HELPER = "swiftpm-testing-helper"
TIME = "time"
MEMORY = "memory"
MEGABYTE = 1_000_000
MACOS = sys.platform == "darwin"
# struct rusage_info_v0 in <sys/resource.h>: a 16-byte uuid, then these fields and more, each 64 bits.
FOOTPRINT_FIELD = 2 + 7
RUSAGE_FIELDS = 2 + 10


class ProcessError(Exception):
    """The run cannot go on safely."""


@dataclass(frozen=True)
class Limits:
    """How much a command may use before it is stopped. The CPU limit is for each process on its own."""

    seconds: float
    memory_mb: int
    cpu_seconds: int | None = None


@dataclass
class Readings:
    """What was read while a command ran."""

    # The most memory a test helper had.
    helper_mb: float = 0.0
    # The longest the command went without a reading, from its start to its end.
    longest_gap: float = 0.0
    # The least memory the machine had available, or None if the command ended before the first reading.
    lowest_available_mb: float | None = None


@dataclass(frozen=True)
class Finished:
    """What a command printed, and its exit status, or None and the limit it passed: TIME or MEMORY."""

    status: int | None
    output: str
    stopped_by: str
    readings: Readings


@dataclass(frozen=True)
class Process:
    """One process, as it was in one listing."""

    pid: int
    parent: int
    started: str
    command: str

    @property
    def identity(self) -> tuple[int, str]:
        """What stays the same while it lives, and tells it from a later process that is given its number.

        Its parent becomes 1 when the parent ends, and an exec changes its command.
        """
        return self.pid, self.started


def read(command: Sequence[str]) -> str:
    """What a short system command prints.

    Raises:
        ProcessError: it fails, or takes too long.
    """
    try:
        return subprocess.run(
            command, capture_output=True, text=True, errors="replace", check=True, timeout=SAMPLE_LIMIT_SECONDS
        ).stdout
    except (OSError, subprocess.SubprocessError) as error:
        message = f"cannot read {command[0]}: {error}"
        raise ProcessError(message) from error


def running() -> list[Process]:
    """Every process on the machine that has not ended.

    Raises:
        ProcessError: ``ps`` cannot be read.
    """
    row = re.compile(r"\s*(\d+)\s+(\d+)\s+(\S+)\s+(\S+\s+\S+\s+\S+\s+\S+\s+\S+)\s?(.*)")
    lines = read(["/bin/ps", "-axww", "-o", "pid=,ppid=,stat=,lstart=,command="]).splitlines()
    rows = [row.fullmatch(line) for line in lines]
    if not rows or None in rows:
        message = "cannot read the list of processes"
        raise ProcessError(message)
    return [Process(int(r[1]), int(r[2]), r[4], r[5]) for r in rows if r and not r[3].startswith("Z")]


def memory_mb(pid: int) -> float:
    """The memory of one process, compressed and swapped pages included; 0 if it has ended.

    Raises:
        ProcessError: the system does not say.
    """
    if not MACOS:
        try:
            status = Path(f"/proc/{pid}/status").read_text(encoding="utf-8")
        except (FileNotFoundError, ProcessLookupError):
            return 0
        return sum(int(size) for size in re.findall(r"^Vm(?:RSS|Swap):\s+(\d+) kB$", status, re.MULTILINE)) / 1000
    usage = (ctypes.c_uint64 * RUSAGE_FIELDS)()
    if ctypes.CDLL(None, use_errno=True).proc_pid_rusage(pid, 0, usage) != 0:
        if ctypes.get_errno() == errno.ESRCH:
            return 0
        message = f"cannot read the memory of process {pid}: {os.strerror(ctypes.get_errno())}"
        raise ProcessError(message)
    return int(usage[FOOTPRINT_FIELD]) / MEGABYTE


def available_mb() -> float:
    """The memory the machine can still give out.

    Raises:
        ProcessError: the system does not say.
    """
    if MACOS:
        listing = read(["/usr/bin/vm_stat"])
        size = re.search(r"page size of (\d+) bytes", listing)
        pages = re.findall(r"^Pages (?:free|inactive|speculative):\s+(\d+)\.$", listing, re.MULTILINE)
        kinds = 3
        if size and len(pages) == kinds:
            return sum(map(int, pages)) * int(size[1]) / MEGABYTE
    elif match := re.search(r"^MemAvailable:\s+(\d+) kB$", read(["/bin/cat", "/proc/meminfo"]), re.MULTILINE):
        return int(match[1]) / 1000
    message = "cannot read the available memory"
    raise ProcessError(message)


class Owned:
    """The processes of one run."""

    def __init__(self, root: int, folder: Path) -> None:
        """Own process ``root``, its descendants, and every process whose command line names a path in ``folder``."""
        self.root = root
        self.inside = re.compile(rf"(?:^|[\s=]){re.escape(str(folder))}(?:/|\s|$)")
        # Those in the latest listing. One that is not in a listing has ended, and its number may be given again.
        self.latest: list[Process] = []

    def alive(self) -> list[Process]:
        """Those still running. The folder finds one whose parent ended before it was ever seen.

        Raises:
            ProcessError: the processes cannot be listed.
        """
        everything = [process for process in running() if process.pid != os.getpid()]
        known = {process.identity for process in self.latest}
        found = {
            process
            for process in everything
            if process.pid == self.root or process.identity in known or self.inside.search(process.command)
        }
        while more := {each for each in everything if each.parent in {one.pid for one in found}} - found:
            found |= more
        self.latest = sorted(found, key=lambda process: process.pid)
        return self.latest

    def stop(self) -> None:
        """Kill them all, and look again until none is left.

        Each round lists them afresh and kills only what that listing has. When
        it cannot be read, those of the latest one that could are killed.

        Raises:
            ProcessError: one is still there after the limit, or they cannot be listed.
        """
        deadline = time.monotonic() + STOP_LIMIT_SECONDS
        while True:
            unreadable = None
            try:
                left = self.alive()
            except ProcessError as error:
                unreadable = error
                left = self.latest
                # In case it was never listed. Nobody else can have its number before run() waits for it.
                kill(self.root)
            for process in left:
                kill(process.pid)
            if unreadable is None and not left:
                return
            if time.monotonic() > deadline:
                names = ", ".join(f"{process.pid} {process.command[:80]}" for process in left)
                message = f"these processes may still be running, so stop them by hand: {names or self.root}"
                raise ProcessError(message) from unreadable
            time.sleep(POLL_SECONDS)


def kill(pid: int) -> None:
    """End one process now, if it is still there."""
    try:
        os.kill(pid, signal.SIGKILL)
    except ProcessLookupError:
        return


def run(arguments: Sequence[str], folder: Path, limits: Limits) -> Finished:
    """Run a command in ``folder``, the run's own temporary folder, and stop everything it started.

    Raises:
        ProcessError: a process could not be stopped or measured, or the machine is short of memory.
    """
    folder = folder.resolve()
    printed = folder / "output.txt"
    command = list(arguments)
    if limits.cpu_seconds is not None:
        # Soft and hard, and inherited by every process the command starts.
        command = ["/bin/sh", "-c", 'ulimit -t "$0" && exec "$@"', str(limits.cpu_seconds), *command]
    # A file and not a pipe: a process that outlives the command would hold the pipe open.
    with printed.open("wb") as output:
        process = subprocess.Popen(
            command, cwd=folder, stdin=subprocess.DEVNULL, stdout=output, stderr=output, start_new_session=True
        )
    owned = Owned(process.pid, folder)
    readings = Readings()
    try:
        stopped_by = watch(owned, limits, readings)
    finally:
        # Before wait(): until then no other process can be given the command's number.
        try:
            owned.stop()
        finally:
            process.wait()
    text = printed.read_text(encoding="utf-8", errors="replace")
    return Finished(None if stopped_by else process.returncode, text, stopped_by, readings)


def watch(owned: Owned, limits: Limits, readings: Readings) -> str:
    """Wait for the command to end, and return "" or the limit that it or a descendant passed.

    Raises:
        ProcessError: a reading failed, or the machine is short of memory.
    """
    previous = time.monotonic()
    deadline = previous + limits.seconds
    while True:
        alive = owned.alive()
        memory = {process: memory_mb(process.pid) for process in alive}
        now = time.monotonic()
        readings.longest_gap = max(readings.longest_gap, now - previous)
        previous = now
        helpers = (used for process, used in memory.items() if HELPER in process.command)
        readings.helper_mb = max(readings.helper_mb, *helpers, 0)
        if all(process.pid != owned.root for process in alive):
            return ""
        if any(used > limits.memory_mb for used in memory.values()):
            return MEMORY
        if now > deadline:
            return TIME
        available = available_mb()
        readings.lowest_available_mb = min(available, readings.lowest_available_mb or available)
        if available < MINIMUM_AVAILABLE_MB:
            message = f"stopped: only {available:.0f} MB of memory is available on this machine"
            raise ProcessError(message)
        time.sleep(POLL_SECONDS)
