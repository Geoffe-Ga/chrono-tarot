"""Tests for the settings-pin check, run by pytest from scripts/check-all.sh (#124).

The UI tests pin every setting off with ``-<key> NO`` launch arguments
(``XCUIApplication.settingsOff``), and the keys are ``Setting``'s raw values in
ChronoTarotKit. Nothing in Swift can see both lists, so this check compares
them. Each test writes the two files into a temporary tree laid out like the
repository and runs the script on it, as check-all does on the real tree.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SCRIPT = ROOT / "scripts" / "ci" / "settings_pins.py"
SETTING = Path("Packages/ChronoTarotKit/Sources/Settings/Setting.swift")
PINS = Path("App/ChronoTarotUITests/XCUIApplication+Settings.swift")
KEYS = ["reversals", "quickReveal", "swipeHintRetired"]


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def setting_enum(body: str) -> str:
    """A ``Setting.swift`` whose enum holds ``body``, under a doc comment that says ``case``."""
    return (
        "/// The raw value is the setting's key. A UI test pins each case off.\n"
        "/// case notASetting is prose, and so is this line.\n"
        "public enum Setting: String, CaseIterable, Sendable {\n"
        f"{body}"
        "}\n"
    )


def cases(keys: list[str]) -> str:
    """One documented ``case`` line per key."""
    return "".join(f"  /// Whether {key} is on; case wordsInProse.\n  case {key}\n\n" for key in keys)


def pins_file(array: str) -> str:
    """An ``XCUIApplication+Settings.swift`` whose ``settingsOff`` is ``array``."""
    return (
        "import XCUIAutomation\n\n"
        "extension XCUIApplication {\n"
        '  /// Pins every setting off, e.g. ["-notAPin", "NO"] in prose.\n'
        f"  static let settingsOff = {array}\n"
        "}\n"
    )


def pin_array(keys: list[str], value: str = "NO") -> str:
    """The Swift array literal that pins ``keys`` to ``value``."""
    return "[" + ", ".join(f'"-{key}", "{value}"' for key in keys) + "]"


def write_tree(tmp_path: Path, setting: str | None, pins: str | None) -> Path:
    """Write the two files (``None`` leaves one out) and return the tree's root."""
    for relative, text in ((SETTING, setting), (PINS, pins)):
        if text is not None:
            path = tmp_path / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
    return tmp_path


def run_check(root: Path) -> subprocess.CompletedProcess[str]:
    """Run the check on the tree at ``root``."""
    return subprocess.run(
        [sys.executable, str(SCRIPT), "--root", str(root)],
        capture_output=True,
        text=True,
        check=False,
        timeout=60,
    )


def expect_failure(result: subprocess.CompletedProcess[str], *needles: str) -> None:
    """Expect the check to fail, saying each of ``needles`` on stderr."""
    expect(result.returncode == 1, f"expected exit 1, got {result.returncode}: {result.stderr}")
    for needle in needles:
        expect(needle in result.stderr, f"expected {needle!r} in stderr, got: {result.stderr}")


def test_matching_keys_with_every_pin_off_pass(tmp_path: Path) -> None:
    """Every case pinned, every pin NO: the check passes and says what it compared."""
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(pin_array(KEYS)))
    result = run_check(root)
    expect(result.returncode == 0, f"expected exit 0, got {result.returncode}: {result.stderr}")
    expect("3 settings" in result.stdout, f"the pass should name how many it compared: {result.stdout}")


def test_an_unpinned_setting_fails_the_gate(tmp_path: Path) -> None:
    """A new case (#43's active deck) that the UI tests do not pin fails, naming it."""
    root = write_tree(tmp_path, setting_enum(cases([*KEYS, "activeDeck"])), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "activeDeck", "not pinned")


def test_a_pin_with_no_setting_fails_the_gate(tmp_path: Path) -> None:
    """A renamed case leaves a stale pin, which no longer pins anything: it fails, naming both."""
    renamed = ["reversed", "quickReveal", "swipeHintRetired"]
    root = write_tree(tmp_path, setting_enum(cases(renamed)), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "-reversals", "reversed")


def test_a_pin_that_is_not_off_fails_the_gate(tmp_path: Path) -> None:
    """A pin must turn its setting off; YES would leak a setting into every UI test."""
    array = '["-reversals", "YES", "-quickReveal", "NO", "-swipeHintRetired", "NO"]'
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    expect_failure(run_check(root), "-reversals", "YES")


def test_several_cases_on_one_line_are_each_read(tmp_path: Path) -> None:
    """``case a, b`` declares two settings, and both must be pinned."""
    body = "  case reversals, quickReveal\n  case swipeHintRetired, activeDeck\n"
    root = write_tree(tmp_path, setting_enum(body), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "activeDeck")


def test_an_explicit_raw_value_is_the_key(tmp_path: Path) -> None:
    """``case reversals = "allowReversals"`` keeps its setting under the raw value, not the name."""
    body = '  case reversals = "allowReversals"\n  case quickReveal\n  case swipeHintRetired\n'
    pinned = ["allowReversals", "quickReveal", "swipeHintRetired"]
    passing = write_tree(tmp_path / "pass", setting_enum(body), pins_file(pin_array(pinned)))
    result = run_check(passing)
    expect(result.returncode == 0, f"expected exit 0, got {result.returncode}: {result.stderr}")
    stale = write_tree(tmp_path / "stale", setting_enum(body), pins_file(pin_array(KEYS)))
    expect_failure(run_check(stale), "allowReversals", "-reversals")


def test_a_raw_value_it_cannot_read_fails_closed(tmp_path: Path) -> None:
    """A raw value that is not a plain string literal is refused, not guessed at."""
    body = '  case reversals = "a\\(b)"\n  case quickReveal\n  case swipeHintRetired\n'
    root = write_tree(tmp_path, setting_enum(body), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "cannot read", "reversals")


def test_a_case_line_it_cannot_read_fails_closed(tmp_path: Path) -> None:
    """A case with an associated value, or a malformed list, is refused, not skipped."""
    for name, body in {
        "associated": "  case reversals(Bool)\n  case quickReveal\n  case swipeHintRetired\n",
        "trailing-comma": "  case reversals,\n  case quickReveal\n  case swipeHintRetired\n",
    }.items():
        root = write_tree(tmp_path / name, setting_enum(body), pins_file(pin_array(KEYS)))
        expect_failure(run_check(root), "cannot read")


def test_a_case_line_that_starts_with_an_attribute_fails_closed(tmp_path: Path) -> None:
    """``@available(*, deprecated) case oldKey`` declares a setting, so it is refused, not skipped (#143)."""
    for name, line in {
        "attribute": "  @available(*, deprecated) case oldKey\n",
        "modifier": "  indirect case oldKey\n",
        "attribute-with-arguments": '  @available(*, deprecated, message: "gone") case oldKey\n',
        "two-attributes": "  @objc @available(*, deprecated) case oldKey\n",
    }.items():
        root = write_tree(tmp_path / name, setting_enum(cases(KEYS) + line), pins_file(pin_array(KEYS)))
        expect_failure(run_check(root), "cannot read", "oldKey")


def test_the_word_case_elsewhere_in_the_enum_is_not_a_case(tmp_path: Path) -> None:
    """``case`` in a string, an ``if case`` and a one-line ``switch`` declare nothing, so the check passes."""
    members = (
        '  var label: String { "just in case" }\n'
        "  var isReversals: Bool { if case .reversals = self { true } else { false } }\n"
        "  var order: Int { switch self { case .reversals: 0 default: 1 } }\n"
    )
    root = write_tree(tmp_path, setting_enum(cases(KEYS) + members), pins_file(pin_array(KEYS)))
    result = run_check(root)
    expect(result.returncode == 0, f"expected exit 0, got {result.returncode}: {result.stderr}")


def test_comments_in_the_enum_are_not_cases(tmp_path: Path) -> None:
    """A trailing comment, or a block comment whose line reads ``case``, declares nothing."""
    body = "  case reversals // the draw's\n  /*\n  case ghost\n  */\n  case quickReveal\n  case swipeHintRetired\n"
    root = write_tree(tmp_path, setting_enum(body), pins_file(pin_array(KEYS)))
    result = run_check(root)
    expect(result.returncode == 0, f"expected exit 0, got {result.returncode}: {result.stderr}")


def test_no_cases_fails_closed(tmp_path: Path) -> None:
    """An enum the check reads no case from is a parse failure, not an empty match."""
    root = write_tree(tmp_path, setting_enum(""), pins_file("[]"))
    expect_failure(run_check(root), "no case")


def test_a_setting_enum_that_is_not_string_backed_fails_closed(tmp_path: Path) -> None:
    """Without String raw values there are no keys to compare."""
    text = setting_enum(cases(KEYS)).replace("Setting: String,", "Setting:")
    root = write_tree(tmp_path, text, pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "enum Setting")


def test_no_settings_off_fails_closed(tmp_path: Path) -> None:
    """A pins file without ``settingsOff`` fails, as does a missing file."""
    renamed = pins_file(pin_array(KEYS)).replace("settingsOff", "settingsPinned")
    root = write_tree(tmp_path / "renamed", setting_enum(cases(KEYS)), renamed)
    expect_failure(run_check(root), "settingsOff")
    missing = write_tree(tmp_path / "missing", setting_enum(cases(KEYS)), None)
    expect_failure(run_check(missing), str(PINS))
    no_enum = write_tree(tmp_path / "no-enum", None, pins_file(pin_array(KEYS)))
    expect_failure(run_check(no_enum), str(SETTING))


def test_an_empty_or_odd_pin_array_fails_closed(tmp_path: Path) -> None:
    """An empty array, or one that is not key-value pairs, is refused."""
    for name, array in {
        "empty": "[]",
        "odd": '["-reversals", "NO", "-quickReveal"]',
    }.items():
        root = write_tree(tmp_path / name, setting_enum(cases(KEYS)), pins_file(array))
        expect_failure(run_check(root), "settingsOff")


def test_a_pin_key_without_a_dash_fails_closed(tmp_path: Path) -> None:
    """``UserDefaults`` reads only ``-<key>`` arguments, so a key without the dash pins nothing."""
    array = '["reversals", "NO", "-quickReveal", "NO", "-swipeHintRetired", "NO"]'
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    expect_failure(run_check(root), "`reversals`", "no leading `-`")


def test_a_pin_array_it_cannot_read_fails_closed(tmp_path: Path) -> None:
    """Anything but string literals in the array (a constant, a call) is refused."""
    array = '["-reversals", off, "-quickReveal", "NO", "-swipeHintRetired", "NO"]'
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    expect_failure(run_check(root), "cannot read", "settingsOff")


def test_a_pin_array_over_several_lines_is_read(tmp_path: Path) -> None:
    """SwiftFormat may wrap the array, one pair per line, with a trailing comma."""
    array = '[\n    "-reversals", "NO",\n    "-quickReveal", "NO",\n    "-swipeHintRetired", "NO",\n  ]'
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    result = run_check(root)
    expect(result.returncode == 0, f"expected exit 0, got {result.returncode}: {result.stderr}")


def test_the_repository_pins_every_setting() -> None:
    """The real tree passes: the gate runs this same check on it."""
    result = run_check(ROOT)
    expect(result.returncode == 0, f"expected exit 0 on the repository, got {result.returncode}: {result.stderr}")
