"""The deck tool reaches the Swift validator's verdict on every shared fixture.

``Fixtures/expectations.json`` lists, for each fixture, the rule identifiers
Swift reports, in order. ``TarotCoreTests/SharedExpectationsTests.swift``
checks the Swift side against the same file, so the two languages cannot drift
apart without one of the suites failing (docs/SPEC.md 8.4, TOOL-3).
"""

from __future__ import annotations

import json
import re
import sys
import unicodedata

from deck_tool import manifest, schema, text, validate
from deck_tool.rules import DecodeError, Rule
from deck_tool.tests.support import (
    BASE_TEXT,
    BASE_TEXTS,
    DECKS,
    FIXTURES,
    ROOT,
    VALID_PACK,
    expect,
    expectations,
    unicode_version,
    white_space,
)

# deck-validate and deck-budget each name the interpreter they run on.
DECK_HOOKS = 2


def pack_files(name: str) -> frozenset[str]:
    """A fixture pack's files, the way the Swift tests list them.

    A fixture that breaks a rule other than the image rule holds only its
    ``deck.json``, so it borrows the valid pack's images.
    """
    own = validate.pack_files(DECKS / name)
    return validate.pack_files(VALID_PACK) if own == {"deck.json"} else own


def test_every_deck_fixture_has_an_expectation_and_every_expectation_a_fixture() -> None:
    """A new Swift fixture without an entry here, or a stale entry, fails."""
    on_disk = {path.name for path in DECKS.iterdir() if path.is_dir()}
    listed = set(expectations()["decks"])
    expect(on_disk == listed, f"fixture packs {sorted(on_disk ^ listed)} are on one side only")


def test_every_base_text_fixture_has_an_expectation_and_every_expectation_a_fixture() -> None:
    """The same parity for the base-text fixtures."""
    on_disk = {path.relative_to(BASE_TEXTS).as_posix() for path in BASE_TEXTS.rglob("base-text.json")}
    listed = set(expectations()["baseText"])
    expect(on_disk == listed, f"base-text fixtures {sorted(on_disk ^ listed)} are on one side only")


def test_every_expected_rule_is_a_rule_the_tool_knows() -> None:
    """The expectations file names only rule identifiers both languages define."""
    known = {rule.value for rule in Rule}
    named = {rule for section in expectations().values() for rules in section.values() for rule in rules}
    expect(named <= known, f"unknown rule identifiers {sorted(named - known)}")


def test_every_deck_fixture_breaks_exactly_the_rules_swift_reports() -> None:
    """Each pack yields the Swift rule identifiers, in Swift's order."""
    for name, rules in sorted(expectations()["decks"].items()):
        found = [v.rule.value for v in validate.validate_pack(DECKS / name, BASE_TEXT, pack_files(name))]
        expect(found == rules, f"{name}: expected {rules}, found {found}")


def test_every_base_text_fixture_breaks_exactly_the_rules_swift_reports() -> None:
    """The valid pack, layered on each base text, yields the Swift rule identifiers."""
    for path, rules in sorted(expectations()["baseText"].items()):
        found = [
            v.rule.value for v in validate.validate_pack(VALID_PACK, BASE_TEXTS / path, pack_files(VALID_PACK.name))
        ]
        expect(found == rules, f"{path}: expected {rules}, found {found}")


def test_the_schema_and_the_decoder_agree_on_every_deck_fixture() -> None:
    """The schema rejects exactly the manifests the decoder rejects (TOOL-3)."""
    for name in sorted(expectations()["decks"]):
        try:
            document = validate.read_document(DECKS / name / "deck.json")
        except DecodeError:
            continue  # Not JSON text that both could read, such as a lone surrogate.
        try:
            manifest.decode_manifest(document)
        except DecodeError:
            decodes = False
        else:
            decodes = True
        conforms = not schema.schema_violations(document)
        expect(decodes == conforms, f"{name}: decoder says {decodes}, schema says {conforms}")


def test_the_expectations_file_is_well_formed() -> None:
    """The four sections exist and every rule entry is a list of strings."""
    loaded = json.loads((DECKS.parent / "expectations.json").read_text(encoding="utf-8"))
    sections = {"decks", "baseText", "whiteSpace", "unicodeVersion"}
    expect(set(loaded) == sections, f"unexpected sections {sorted(loaded)}")
    for section in expectations().values():
        for rules in section.values():
            expect(all(isinstance(rule, str) for rule in rules), f"not a list of rule identifiers: {rules}")


def test_the_byte_order_mark_fixture_still_has_its_mark() -> None:
    """A hook that strips byte order marks would make that fixture prove nothing."""
    data = (BASE_TEXTS / "byte-order-mark" / "base-text.json").read_bytes()
    expect(data.startswith(b"\xef\xbb\xbf"), "the byte-order-mark fixture has lost its mark")


def test_white_space_is_the_list_both_languages_check() -> None:
    """Python's White_Space set is the shared list; the Swift tests check Unicode.Scalar against it."""
    expect(sorted(text.WHITE_SPACE) == white_space(), f"{sorted(text.WHITE_SPACE)} != {white_space()}")


def test_python_reads_text_by_the_unicode_version_the_fixtures_assume() -> None:
    """``unicodedata`` is pinned, so a new Python cannot change the tool's case mappings unnoticed.

    Swift's runtime may be newer (docs/linting.md, "Deck packs"); the Swift
    tests check that it is at least this version.
    """
    pinned = unicode_version()
    expect(unicodedata.unidata_version == pinned, f"unicodedata is {unicodedata.unidata_version}, fixtures {pinned}")


def test_every_fixture_scalar_is_assigned_in_the_pinned_unicode_version() -> None:
    """A fixture that used a newer character would test a case both languages may read differently."""
    for path in sorted(FIXTURES.rglob("*.json")):
        text = path.read_text(encoding="utf-8")
        escaped = (chr(int(code, 16)) for code in re.findall(r"\\u([0-9A-Fa-f]{4})", text))
        unassigned = {f"U+{ord(scalar):04X}" for scalar in (*text, *escaped) if _unassigned(scalar)}
        expect(
            not unassigned,
            f"{path.relative_to(FIXTURES)}: {sorted(unassigned)} unassigned in Unicode {unicode_version()}",
        )


def test_the_deck_hooks_run_on_the_interpreter_whose_unicode_is_pinned() -> None:
    """The hooks name this interpreter, so the hook and the tests read text alike."""
    config = (ROOT / ".pre-commit-config.yaml").read_text(encoding="utf-8")
    hooked = re.findall(r"^ +language_version: (\S+)$", config, re.MULTILINE)
    running = f"python{sys.version_info.major}.{sys.version_info.minor}"
    expect(hooked == [running] * DECK_HOOKS, f"the deck hooks run on {hooked}, the tests on {running}")


def _unassigned(scalar: str) -> bool:
    """Whether the scalar has no character in Python's Unicode version (general category Cn)."""
    return unicodedata.category(scalar) == "Cn"
