"""Tests that the Discord recap fits this repository, run by pytest from scripts/check-all.sh.

The recap's scripts are vendored from well-worn-tools, which tests their
arithmetic. These tests cover what depends on this repository: the verdict line
its review workflow posts, and the labels .github/workflows/ralph-recap.yml
leaves out of the backlog. Nothing here touches the network.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import importlib
import os
import re
import sys
from pathlib import Path
from typing import TYPE_CHECKING
from unittest import mock

if TYPE_CHECKING:
    from types import ModuleType

ROOT = Path(__file__).resolve().parents[3]
SKILL_SCRIPTS = ROOT / ".claude" / "skills" / "discord-ralph-recap" / "scripts"
RECAP_WORKFLOW = ROOT / ".github" / "workflows" / "ralph-recap.yml"
REVIEW_WORKFLOW = ROOT / ".github" / "workflows" / "claude-code-review.yml"
VERDICTS = ("LGTM", "COMMENTS", "CHANGES_REQUESTED")


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def load_recap() -> ModuleType:
    """The vendored recap script, which imports its sibling ``stats``."""
    with mock.patch.object(sys, "path", [str(SKILL_SCRIPTS), *sys.path]):
        return importlib.import_module("recap")


def only_match(pattern: str, workflow: Path) -> str:
    """The first group of ``pattern``, which must occur exactly once in ``workflow``."""
    found = re.findall(pattern, workflow.read_text(encoding="utf-8"))
    expect(len(found) == 1, f"{workflow.name} has {len(found)} matches for {pattern!r}, not one")
    return str(found[0])


def workflow_labels() -> str:
    """The value the workflow gives RALPH_EXCLUDE_LABELS, folded as YAML's ``>-`` folds it."""
    return " ".join(only_match(r"RALPH_EXCLUDE_LABELS: >-\n((?: {12}\S.*\n)+)", RECAP_WORKFLOW).split())


def test_the_recap_reads_every_verdict_the_review_workflow_posts() -> None:
    """The review step's own format string, filled in, is read back as the same verdict."""
    recap = load_recap()
    line = only_match(r"printf '([^']*Verdict: %s[^']*)'", REVIEW_WORKFLOW).replace("\\n", "\n")
    for verdict in VERDICTS:
        found = recap.stats.normalize_verdict("## Summary\nReads well." + line % verdict)
        expect(found == verdict, f"{verdict} was read as {found}")


def test_the_workflow_keeps_every_label_the_script_leaves_out() -> None:
    """Setting the variable replaces the script's list, so the workflow must repeat all of it."""
    missing = set(load_recap().DEFAULT_EXCLUDE_LABELS) - set(workflow_labels().split())
    expect(not missing, f"ralph-recap.yml drops {sorted(missing)}")


def test_the_backlog_leaves_out_issues_that_wait_on_the_owner() -> None:
    """Epics, needs-owner issues and pull requests are not work the loop can pick up."""
    recap = load_recap()
    workable: list[dict[str, object]] = [
        {"labels": [{"name": "bug"}, {"name": "area:journal"}]},
        {"labels": []},
    ]
    left_out: list[dict[str, object]] = [
        {"labels": [{"name": "epic"}]},
        {"labels": [{"name": "polish"}, {"name": "needs-owner"}]},
        {"labels": [], "pull_request": {}},
    ]
    with (
        mock.patch.object(recap, "_gh_get_paged", return_value=workable + left_out),
        mock.patch.dict(os.environ, {"RALPH_EXCLUDE_LABELS": workflow_labels()}),
    ):
        backlog = recap.count_open_backlog("owner/repo", token="")
    expect(backlog == len(workable), f"counted {backlog} issues, not {len(workable)}")
