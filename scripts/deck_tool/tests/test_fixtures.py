"""The deck tool reaches the Swift validator's verdict on every shared fixture.

``Fixtures/expectations.json`` lists, for each fixture, the rule identifiers
Swift reports, in order. ``TarotCoreTests/SharedExpectationsTests.swift``
checks the Swift side against the same file, so the two languages cannot drift
apart without one of the suites failing (docs/SPEC.md 8.4, TOOL-3).
"""

from __future__ import annotations

import json

from deck_tool import manifest, schema, validate
from deck_tool.rules import DecodeError, Rule
from deck_tool.tests.support import BASE_TEXT, BASE_TEXTS, DECKS, VALID_PACK, expect, expectations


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
        document = validate.read_document(DECKS / name / "deck.json")
        try:
            manifest.decode_manifest(document)
        except DecodeError:
            decodes = False
        else:
            decodes = True
        conforms = not schema.schema_violations(document)
        expect(decodes == conforms, f"{name}: decoder says {decodes}, schema says {conforms}")


def test_the_expectations_file_is_well_formed() -> None:
    """Both sections exist and every entry is a list of strings."""
    loaded = json.loads((DECKS.parent / "expectations.json").read_text(encoding="utf-8"))
    expect(set(loaded) == {"decks", "baseText"}, f"unexpected sections {sorted(loaded)}")
    for section in loaded.values():
        for rules in section.values():
            expect(all(isinstance(rule, str) for rule in rules), f"not a list of rule identifiers: {rules}")
