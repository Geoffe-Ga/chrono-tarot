#!/usr/bin/env python3
"""Fail when the UI tests' settings pins drift from ``Setting``'s raw values (#124).

The UI tests launch the app with ``XCUIApplication.settingsOff``, a list of
``-<key> NO`` launch arguments that ``UserDefaults`` reads ahead of anything
stored, so no setting left over from an earlier run leaks into a test (QE-8,
docs/adr/0020). The keys are the raw values of ``Setting`` in ChronoTarotKit.
The UI-test target cannot import the package's ``Settings`` module, so nothing
in Swift ties the two lists together: a renamed or new case would quietly stop
being pinned. This check reads both files and compares them.

It passes only when the set of ``Setting`` raw values equals the set of pinned
keys and every pin's value is ``NO``. It fails closed: a file it cannot find,
an enum that is not String-backed, no cases, a case or raw value it cannot
read (a case line that starts with an attribute or a modifier included), no
``settingsOff``, an array that is empty, odd-length or holds anything but
string literals, or a key without its leading ``-``, each fails with a
message that names what it could not read.

It compares keys only. A setting that is not a Bool (#43's active deck) needs a
pin value other than ``NO``, and fails here until that work extends the pin.

Usage: scripts/ci/settings_pins.py [--root PATH]
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SETTING = Path("Packages/ChronoTarotKit/Sources/Settings/Setting.swift")
PINS = Path("App/ChronoTarotUITests/XCUIApplication+Settings.swift")
OFF = "NO"
PREFIX = "settings_pins:"

ENUM_HEAD = re.compile(r"\benum\s+Setting\s*:\s*(?P<inherits>[^{]*)\{")
BLOCK_COMMENT = re.compile(r"/\*.*?\*/", re.DOTALL)
CASE_LINE = re.compile(r"^case\s+(?P<items>.*)$")
PREFIXED_CASE = re.compile(r"^(@\w+(\([^)]*\))?\s+|indirect\s+)+case\b")
CASE_ITEM = re.compile(r'^(?P<name>[A-Za-z_][A-Za-z0-9_]*)(?:\s*=\s*"(?P<raw>[^"\\]*)")?$')
SETTINGS_OFF = re.compile(r"\bstatic\s+let\s+settingsOff\s*=\s*\[(?P<body>[^\]]*)\]")
STRING_LITERAL = re.compile(r'"(?P<text>[^"\\]*)"')
SEPARATOR = re.compile(r"^[\s,]*$")


class PinError(Exception):
    """A file the check cannot read the way it expects."""


def strip_comments(text: str) -> str:
    """Remove block comments, then each line's ``//`` comment."""
    without_blocks = BLOCK_COMMENT.sub("", text)
    return "\n".join(line.split("//", 1)[0] for line in without_blocks.splitlines())


def enum_body(text: str) -> str:
    """The text between ``enum Setting``'s braces. It must be String-backed."""
    head = ENUM_HEAD.search(text)
    if head is None:
        message = f"{SETTING}: no `enum Setting` found"
        raise PinError(message)
    inherits = [name.strip() for name in head["inherits"].split(",")]
    if "String" not in inherits:
        message = f"{SETTING}: `enum Setting` is not String-backed, so it has no keys to compare"
        raise PinError(message)
    depth = 1
    for index in range(head.end(), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[head.end() : index]
    message = f"{SETTING}: `enum Setting` has no closing brace"
    raise PinError(message)


def setting_keys(text: str) -> list[str]:
    """Every raw value of ``Setting``, in declaration order."""
    keys: list[str] = []
    for raw_line in enum_body(strip_comments(text)).splitlines():
        line = raw_line.strip()
        if not (match := CASE_LINE.match(line)):
            # A case after an attribute or a modifier (`@available(...) case
            # oldKey`) still declares a setting, so it is refused, not skipped.
            # `case` elsewhere (a string, `if case`, a one-line `switch`) is not.
            if PREFIXED_CASE.match(line):
                message = f"{SETTING}: cannot read the case line `{line}`"
                raise PinError(message)
            continue
        for raw_item in match["items"].split(","):
            item = CASE_ITEM.match(raw_item.strip())
            if item is None:
                message = f"{SETTING}: cannot read the case line `{line}`"
                raise PinError(message)
            keys.append(item["raw"] if item["raw"] is not None else item["name"])
    if not keys:
        message = f"{SETTING}: no case found in `enum Setting`"
        raise PinError(message)
    return keys


def pinned(text: str) -> list[tuple[str, str]]:
    """The ``(key, value)`` pairs of ``settingsOff``, the key without its dash."""
    found = SETTINGS_OFF.search(strip_comments(text))
    if found is None:
        message = f"{PINS}: no `static let settingsOff = [...]` found"
        raise PinError(message)
    body = found["body"]
    # Between and around the string literals there may be only commas and
    # whitespace: a constant or a call is something this check cannot read.
    if not SEPARATOR.match(STRING_LITERAL.sub(",", body)):
        message = f"{PINS}: cannot read `settingsOff`; it must hold only string literals"
        raise PinError(message)
    words = [literal["text"] for literal in STRING_LITERAL.finditer(body)]
    if not words or len(words) % 2:
        message = f"{PINS}: `settingsOff` must hold `-<key>`, `{OFF}` pairs; it holds {len(words)} strings"
        raise PinError(message)
    pairs: list[tuple[str, str]] = []
    for flag, value in zip(words[::2], words[1::2], strict=True):
        if not flag.startswith("-") or len(flag) == 1:
            message = f"{PINS}: the pin `{flag}` has no leading `-`, so UserDefaults would not read it"
            raise PinError(message)
        pairs.append((flag[1:], value))
    return pairs


def compare(keys: list[str], pins: list[tuple[str, str]]) -> list[str]:
    """Every way the pins fail to pin each setting off, empty when they match."""
    problems: list[str] = []
    pinned_keys = {key for key, _ in pins}
    problems += [
        f"`Setting.{key}` is not pinned: add `-{key}`, `{OFF}` to `XCUIApplication.settingsOff`"
        for key in keys
        if key not in pinned_keys
    ]
    problems += [
        f"the pin `-{key}` names no `Setting` case; rename it to the case's raw value ({', '.join(keys)})"
        for key, _ in pins
        if key not in keys
    ]
    problems += [f"the pin `-{key}` is `{value}`; every pin must be `{OFF}`" for key, value in pins if value != OFF]
    return problems


def read(root: Path, relative: Path) -> str:
    """The text of ``relative`` under ``root``."""
    path = root / relative
    if not path.is_file():
        message = f"{relative}: not found under {root}"
        raise PinError(message)
    return path.read_text(encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    """Entry point: print the outcome and return the process exit code."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    parser.add_argument("--root", type=Path, default=ROOT, help="the repository to check (default: this one)")
    arguments = parser.parse_args(argv)
    try:
        keys = setting_keys(read(arguments.root, SETTING))
        pins = pinned(read(arguments.root, PINS))
    except PinError as error:
        print(f"{PREFIX} {error}", file=sys.stderr)
        return 1
    problems = compare(keys, pins)
    if problems:
        for problem in problems:
            print(f"{PREFIX} {problem}", file=sys.stderr)
        return 1
    print(f"{PREFIX} the UI tests pin all {len(keys)} settings off: {', '.join(keys)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
