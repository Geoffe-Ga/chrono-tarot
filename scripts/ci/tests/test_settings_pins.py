"""Tests for the settings-pin check, run by pytest from scripts/check-all.sh (#124).

The UI tests pin every setting off with ``-<key> NO`` launch arguments, and
every list setting empty and every choice unset with ``-<key> ()``
(``XCUIApplication.settingsOff``). The keys are the raw values of ``Setting``,
``SettingList`` and ``SettingChoice`` in ChronoTarotKit. Nothing in Swift can
see all four lists, so this check
compares them. Each test writes the files into a temporary tree laid out like
the repository and runs the script on it, as check-all does on the real tree.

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
SETTING_LIST = Path("Packages/ChronoTarotKit/Sources/Settings/SettingList.swift")
SETTING_CHOICE = Path("Packages/ChronoTarotKit/Sources/Settings/SettingChoice.swift")
PINS = Path("App/ChronoTarotUITests/XCUIApplication+Settings.swift")
KEYS = ["reversals", "quickReveal", "scrollHintRetired"]
LIST_KEYS = ["recentCards"]
CHOICE_KEYS = ["activeDeck"]
LIST_PINS = ', "-recentCards", "()", "-activeDeck", "()"'


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def setting_enum(body: str, name: str = "Setting") -> str:
    """A ``Setting.swift`` whose enum holds ``body``, under a doc comment that says ``case``."""
    return (
        "/// The raw value is the setting's key. A UI test pins each case.\n"
        "/// case notASetting is prose, and so is this line.\n"
        f"public enum {name}: String, CaseIterable, Sendable {{\n"
        f"{body}"
        "}\n"
    )


def list_enum(keys: list[str]) -> str:
    """A ``SettingList.swift`` whose enum has one case per key."""
    return setting_enum(cases(keys), "SettingList")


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


def pin_array(
    keys: list[str],
    value: str = "NO",
    lists: list[str] | None = None,
    list_value: str = "()",
    choice_pins: tuple[tuple[str, str], ...] = (("activeDeck", "()"),),
) -> str:
    """The Swift array literal pinning ``keys`` to ``value``, then ``lists`` (every list by default) to ``list_value``.

    It is one pair per key, in that order, and then ``choice_pins`` as given.
    """
    pairs = [(key, value) for key in keys] + [(key, list_value) for key in (LIST_KEYS if lists is None else lists)]
    pairs += choice_pins
    return "[" + ", ".join(f'"-{key}", "{pin}"' for key, pin in pairs) + "]"


# The list enum every tree holds unless a test gives its own.
LIST_ENUM = list_enum(LIST_KEYS)
# And the choice enum.
CHOICE_ENUM = setting_enum(cases(CHOICE_KEYS), "SettingChoice")


def write_tree(
    tmp_path: Path,
    setting: str | None,
    pins: str | None,
    setting_list: str | None = LIST_ENUM,
    setting_choice: str | None = CHOICE_ENUM,
) -> Path:
    """Write the four files (``None`` leaves one out) and return the tree's root."""
    for relative, text in (
        (SETTING, setting),
        (PINS, pins),
        (SETTING_LIST, setting_list),
        (SETTING_CHOICE, setting_choice),
    ):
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
    expect("1 lists" in result.stdout, f"the pass should name how many lists it compared: {result.stdout}")
    expect("1 choices" in result.stdout, f"the pass should name how many choices it compared: {result.stdout}")


def test_an_unpinned_setting_fails_the_gate(tmp_path: Path) -> None:
    """A new case that the UI tests do not pin fails, naming it."""
    root = write_tree(tmp_path, setting_enum(cases([*KEYS, "haptics"])), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "Setting.haptics", "not pinned")


def test_a_pin_with_no_setting_fails_the_gate(tmp_path: Path) -> None:
    """A renamed case leaves a stale pin, which no longer pins anything: it fails, naming both."""
    renamed = ["reversed", "quickReveal", "scrollHintRetired"]
    root = write_tree(tmp_path, setting_enum(cases(renamed)), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "-reversals", "reversed")


def test_a_pin_that_is_not_off_fails_the_gate(tmp_path: Path) -> None:
    """A pin must turn its setting off; YES would leak a setting into every UI test."""
    array = '["-reversals", "YES", "-quickReveal", "NO", "-scrollHintRetired", "NO"' + LIST_PINS + "]"
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    expect_failure(run_check(root), "-reversals", "YES")


def test_several_cases_on_one_line_are_each_read(tmp_path: Path) -> None:
    """``case a, b`` declares two settings, and both must be pinned."""
    body = "  case reversals, quickReveal\n  case scrollHintRetired, haptics\n"
    root = write_tree(tmp_path, setting_enum(body), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "Setting.haptics")


def test_an_explicit_raw_value_is_the_key(tmp_path: Path) -> None:
    """``case reversals = "allowReversals"`` keeps its setting under the raw value, not the name."""
    body = '  case reversals = "allowReversals"\n  case quickReveal\n  case scrollHintRetired\n'
    pinned = ["allowReversals", "quickReveal", "scrollHintRetired"]
    passing = write_tree(tmp_path / "pass", setting_enum(body), pins_file(pin_array(pinned)))
    result = run_check(passing)
    expect(result.returncode == 0, f"expected exit 0, got {result.returncode}: {result.stderr}")
    stale = write_tree(tmp_path / "stale", setting_enum(body), pins_file(pin_array(KEYS)))
    expect_failure(run_check(stale), "allowReversals", "-reversals")


def test_a_raw_value_it_cannot_read_fails_closed(tmp_path: Path) -> None:
    """A raw value that is not a plain string literal is refused, not guessed at."""
    body = '  case reversals = "a\\(b)"\n  case quickReveal\n  case scrollHintRetired\n'
    root = write_tree(tmp_path, setting_enum(body), pins_file(pin_array(KEYS)))
    expect_failure(run_check(root), "cannot read", "reversals")


def test_a_case_line_it_cannot_read_fails_closed(tmp_path: Path) -> None:
    """A case with an associated value, or a malformed list, is refused, not skipped."""
    for name, body in {
        "associated": "  case reversals(Bool)\n  case quickReveal\n  case scrollHintRetired\n",
        "trailing-comma": "  case reversals,\n  case quickReveal\n  case scrollHintRetired\n",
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
    body = "  case reversals // the draw's\n  /*\n  case ghost\n  */\n  case quickReveal\n  case scrollHintRetired\n"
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
    array = '["reversals", "NO", "-quickReveal", "NO", "-scrollHintRetired", "NO"' + LIST_PINS + "]"
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    expect_failure(run_check(root), "`reversals`", "no leading `-`")


def test_a_pin_array_it_cannot_read_fails_closed(tmp_path: Path) -> None:
    """Anything but string literals in the array (a constant, a call) is refused."""
    array = '["-reversals", off, "-quickReveal", "NO", "-scrollHintRetired", "NO"' + LIST_PINS + "]"
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    expect_failure(run_check(root), "cannot read", "settingsOff")


def test_a_pin_array_over_several_lines_is_read(tmp_path: Path) -> None:
    """SwiftFormat may wrap the array, one pair per line, with a trailing comma."""
    array = (
        '[\n    "-reversals", "NO",\n    "-quickReveal", "NO",\n    "-scrollHintRetired", "NO",\n'
        '    "-recentCards", "()",\n    "-activeDeck", "()",\n  ]'
    )
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(array))
    result = run_check(root)
    expect(result.returncode == 0, f"expected exit 0, got {result.returncode}: {result.stderr}")


def test_the_repository_pins_every_setting() -> None:
    """The real tree passes: the gate runs this same check on it."""
    result = run_check(ROOT)
    expect(result.returncode == 0, f"expected exit 0 on the repository, got {result.returncode}: {result.stderr}")


def test_an_unpinned_list_fails_the_gate(tmp_path: Path) -> None:
    """A list setting the UI tests do not pin would leak an earlier run's list: it fails, naming it."""
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(pin_array(KEYS, lists=[])))
    expect_failure(run_check(root), "SettingList.recentCards", "not pinned", "()")


def test_a_list_pinned_off_or_a_setting_pinned_empty_fails_the_gate(tmp_path: Path) -> None:
    """A list is pinned ``()`` and a switch ``NO``: each kind's pin is refused for the other."""
    list_off = write_tree(tmp_path / "list", setting_enum(cases(KEYS)), pins_file(pin_array(KEYS, list_value="NO")))
    expect_failure(run_check(list_off), "-recentCards", "`NO`", "must be `()`")
    switch_empty = write_tree(tmp_path / "switch", setting_enum(cases(KEYS)), pins_file(pin_array(KEYS, value="()")))
    expect_failure(run_check(switch_empty), "-reversals", "`()`", "must be `NO`")


def test_a_new_list_case_must_be_pinned_and_a_stale_list_pin_fails(tmp_path: Path) -> None:
    """A second list case without a pin fails, and so does a pin left after a list is renamed."""
    added = write_tree(
        tmp_path / "added",
        setting_enum(cases(KEYS)),
        pins_file(pin_array(KEYS)),
        list_enum([*LIST_KEYS, "pinnedCards"]),
    )
    expect_failure(run_check(added), "SettingList.pinnedCards", "not pinned")
    renamed = write_tree(
        tmp_path / "renamed", setting_enum(cases(KEYS)), pins_file(pin_array(KEYS)), list_enum(["recents"])
    )
    expect_failure(run_check(renamed), "-recentCards", "names no", "SettingList.recents")


def test_a_key_in_both_enums_fails_the_gate(tmp_path: Path) -> None:
    """A list and a switch under one key would share one defaults entry, so the pair is refused."""
    root = write_tree(
        tmp_path,
        setting_enum(cases(KEYS)),
        pins_file(pin_array(KEYS)),
        list_enum([*LIST_KEYS, "reversals"]),
    )
    expect_failure(run_check(root), "`reversals` is a key of both `Setting` and `SettingList`")


def test_a_missing_or_unreadable_list_enum_fails_closed(tmp_path: Path) -> None:
    """Without ``SettingList.swift``, or with an enum it cannot read, the check fails rather than passing."""
    missing = write_tree(tmp_path / "missing", setting_enum(cases(KEYS)), pins_file(pin_array(KEYS)), None)
    expect_failure(run_check(missing), str(SETTING_LIST))
    unbacked = list_enum(LIST_KEYS).replace("SettingList: String,", "SettingList:")
    root = write_tree(tmp_path / "unbacked", setting_enum(cases(KEYS)), pins_file(pin_array(KEYS)), unbacked)
    expect_failure(run_check(root), "enum SettingList", "not String-backed")
    empty = write_tree(tmp_path / "empty", setting_enum(cases(KEYS)), pins_file(pin_array(KEYS)), list_enum([]))
    expect_failure(run_check(empty), "no case found in `enum SettingList`")


def test_an_unpinned_choice_fails_the_gate(tmp_path: Path) -> None:
    """A choice the UI tests do not pin would leak an earlier run's deck: it fails, naming it."""
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins_file(pin_array(KEYS, choice_pins=())))
    expect_failure(run_check(root), "SettingChoice.activeDeck", "not pinned", "()")


def test_a_choice_pinned_to_a_value_fails_the_gate(tmp_path: Path) -> None:
    """A choice is pinned unset; a string would choose a deck in every UI test."""
    pins = pins_file(pin_array(KEYS, choice_pins=(("activeDeck", "premium-test"),)))
    root = write_tree(tmp_path, setting_enum(cases(KEYS)), pins)
    expect_failure(run_check(root), "-activeDeck", "`premium-test`", "must be `()`")


def test_a_choice_that_shares_a_key_or_cannot_be_read_fails_closed(tmp_path: Path) -> None:
    """A choice under a list's key is refused, and so is a missing ``SettingChoice.swift``."""
    shared = write_tree(
        tmp_path / "shared",
        setting_enum(cases(KEYS)),
        pins_file(pin_array(KEYS)),
        setting_choice=setting_enum(cases([*CHOICE_KEYS, "recentCards"]), "SettingChoice"),
    )
    expect_failure(run_check(shared), "`recentCards` is a key of both `SettingList` and `SettingChoice`")
    missing = write_tree(
        tmp_path / "missing", setting_enum(cases(KEYS)), pins_file(pin_array(KEYS)), setting_choice=None
    )
    expect_failure(run_check(missing), str(SETTING_CHOICE))
