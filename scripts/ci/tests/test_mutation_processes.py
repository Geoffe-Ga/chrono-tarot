"""Tests for scripts/ci/mutation/processes.py, run by pytest from scripts/check-all.sh.

The stand-ins for a runaway process are bounded: each ends by itself.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import functools
import os
import subprocess
import sys
import time
from typing import TYPE_CHECKING
from unittest import mock

# pytest puts scripts/ci, the directory above this test package, on sys.path.
from mutation import processes

if TYPE_CHECKING:
    from collections.abc import Callable
    from pathlib import Path

GENEROUS = processes.Limits(seconds=60, memory_mb=1000)
# Starts a process in a group of its own, as swift test starts its helper. It
# names a path in the run's folder, as the helper does, and ends after a minute.
ESCAPE = """
import os, subprocess, sys, time
subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)", os.getcwd() + "/x"], process_group=0)
"""


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def refusal(action: Callable[[], object]) -> str:
    """The message of the ProcessError ``action`` raises; fail the test if it raises none."""
    try:
        action()
    except processes.ProcessError as error:
        return str(error)
    message = "no error"
    raise AssertionError(message)


def expect_none_left(folder: Path) -> None:
    """No process on the machine names the folder."""
    left = [process for process in processes.running() if str(folder.resolve()) in process.command]
    expect(left == [], f"left running: {left}")


def run(folder: Path, code: str, limits: processes.Limits = GENEROUS, available_needed: int = 0) -> processes.Finished:
    """Run Python code in ``folder`` under ``limits``, then check that nothing of it is left.

    How much memory the machine has left is not under test, so a busy one does not fail these.
    """
    with mock.patch.object(processes, "MINIMUM_AVAILABLE_MB", available_needed):
        finished = processes.run([sys.executable, "-c", code], folder, limits)
    expect_none_left(folder)
    return finished


def test_the_status_and_output_come_back(tmp_path: Path) -> None:
    """Standard error is part of the output."""
    finished = run(tmp_path, "import sys; print('out', flush=True); sys.exit('err')")
    expect(finished == processes.Finished(1, "out\nerr\n"), f"got {finished}")


def test_an_escaped_process_is_stopped_after_a_command_that_ends(tmp_path: Path) -> None:
    """The command exits at once and leaves an orphan in another process group."""
    expect(run(tmp_path, ESCAPE).status == 0, "the command failed")


def test_an_escaped_process_is_stopped_after_the_time_limit(tmp_path: Path) -> None:
    """Killing the command's own process group would leave it running."""
    finished = run(tmp_path, f"{ESCAPE}\ntime.sleep(60)", processes.Limits(1, 1000))
    expect((finished.status, finished.stopped_by) == (None, "1 s"), f"got {finished}")


def test_a_process_over_the_memory_limit_is_stopped(tmp_path: Path) -> None:
    """It holds 200 MB, over the limit, for up to a minute."""
    code = "import time; held = b'x' * 200_000_000; time.sleep(60)"
    finished = run(tmp_path, code, processes.Limits(50, 100))
    expect((finished.status, finished.stopped_by) == (None, "100 MB of memory"), f"got {finished}")


def test_a_grandchild_inherits_the_hard_cpu_limit(tmp_path: Path) -> None:
    """The limit is read in the process that would run the tests, not in its parent."""
    ask = "import resource; print(resource.getrlimit(resource.RLIMIT_CPU))"
    code = f"import subprocess, sys; subprocess.run([sys.executable, '-c', {ask!r}], process_group=0)"
    expect(run(tmp_path, code, processes.Limits(50, 1000, 7)).output == "(7, 7)\n", "the limit was not inherited")


def test_a_process_that_loops_runs_out_of_cpu_time(tmp_path: Path) -> None:
    """The system ends it, so an orphan ends too when nobody is left to stop it."""
    code = "import time\nend = time.monotonic() + 30\nwhile time.monotonic() < end: pass"
    finished = run(tmp_path, code, processes.Limits(50, 1000, 1))
    expect(finished.status not in {None, 0}, f"got {finished}")


def test_a_reading_that_fails_kills_everything(tmp_path: Path) -> None:
    """Each of the three readings, failing on its own, ends the run with nothing left."""
    for reading in ("memory_mb", "available_mb", "running"):
        folder = tmp_path / reading
        folder.mkdir()
        real = processes.running
        failure = processes.ProcessError("unreadable")
        # The list of processes reads once, fails once, then reads again, so that stop() can check its work.
        effect = [real(), failure, *([mock.DEFAULT] * 200)] if reading == "running" else failure
        fake = mock.Mock(side_effect=effect, wraps=real if reading == "running" else None)
        started = time.monotonic()
        with mock.patch.object(processes, reading, fake):
            message = refusal(functools.partial(run, folder, f"{ESCAPE}\ntime.sleep(60)"))
        expect(message == "unreadable", message)
        expect(time.monotonic() - started < processes.STOP_LIMIT_SECONDS, f"{reading} was not stopped at once")
        expect_none_left(folder)


def test_a_machine_short_of_memory_stops_the_run(tmp_path: Path) -> None:
    """The run ends with an error, which no outcome hides."""
    floor = processes.MINIMUM_AVAILABLE_MB
    with mock.patch.object(processes, "available_mb", return_value=1999.0):
        message = refusal(lambda: run(tmp_path, "import time; time.sleep(60)", available_needed=floor))
    expect("only 1999 MB of memory" in message, message)
    expect_none_left(tmp_path)


def test_a_process_that_will_not_stop_is_an_error(tmp_path: Path) -> None:
    """The run never carries on beside one."""
    immortal = processes.Process(pid=2**30, parent=1, started="now", command="immortal")
    with (
        mock.patch.object(processes, "running", return_value=[immortal]),
        mock.patch.object(processes, "STOP_LIMIT_SECONDS", 0.2),
    ):
        message = refusal(processes.Owned(immortal.pid, tmp_path).stop)
    expect("1073741824 immortal" in message, message)


def test_only_the_runs_own_processes_are_owned(tmp_path: Path) -> None:
    """Another run's helper, a folder with a longer name and a reused number are all left alone."""
    mine, other = tmp_path / "copy", tmp_path / "copy-2"
    table = [
        processes.Process(10, 1, "t", "swift-test"),
        processes.Process(11, 10, "t", "no path"),
        processes.Process(12, 1, "t", f"swiftpm-testing-helper --test-bundle-path {mine}/.build/a"),
        processes.Process(13, 1, "t", f"swiftpm-testing-helper --test-bundle-path {other}/.build/a"),
        processes.Process(14, 1, "t", "swiftpm-testing-helper"),
    ]
    owned = processes.Owned(10, mine)
    with mock.patch.object(processes, "running", return_value=table):
        expect([each.pid for each in owned.alive()] == [10, 11, 12], f"owned {owned.seen}")
    reused = [processes.Process(11, 1, "later", "somebody else's")]
    with mock.patch.object(processes, "running", return_value=reused):
        expect(owned.alive() == [], "owned a process that was given an old number")


def test_the_readings_are_real() -> None:
    """This process is listed, and uses some memory, and so does the machine have some left."""
    expect(os.getpid() in {process.pid for process in processes.running()}, "this process is not listed")
    expect(processes.memory_mb(os.getpid()) > 1, "this process uses no memory")
    ended = subprocess.Popen([sys.executable, "-c", ""])
    ended.wait()
    expect(processes.memory_mb(ended.pid) == 0, "a process that ended uses memory")
    expect(processes.available_mb() > 1, "the machine has no memory")
    message = refusal(lambda: processes.read(["/usr/bin/false"]))
    expect("cannot read /usr/bin/false" in message, message)
