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

# A Garay capital letter, first assigned in Unicode 16.0, after the pinned
# 15.1 (docs/linting.md, "The gap"), and the UTF-16 surrogate pair for it.
GARAY_CAPITAL_A = 0x10D50
HIGH = 0xD803
LOW = 0xDD50
BACKSLASH = chr(0x5C)
BYTE_ORDER_MARK = chr(0xFEFF)
# The characters JSON's two-character escapes stand for, which the scan does not list.
SIMPLE_ESCAPES = frozenset('"/' + BACKSLASH + "\b\f\n\r\t")

# One JSON escape, read left to right: a backslash and the character after it,
# or the four hex digits after a "u". Consuming every escape whole, an escaped
# backslash among them, means a backslash that an escape has used is never
# read as the start of another (#111).
JSON_ESCAPE = re.compile(r"\\(?:u([0-9A-Fa-f]{4})|.)", re.DOTALL)
HIGH_SURROGATES = range(0xD800, 0xDC00)
LOW_SURROGATES = range(0xDC00, 0xE000)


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
        unassigned = _unassigned_scalars(path.read_text(encoding="utf-8"))
        expect(
            not unassigned,
            f"{path.relative_to(FIXTURES)}: {sorted(unassigned)} unassigned in Unicode {unicode_version()}",
        )


def test_the_scan_catches_a_post_15_1_scalar_written_as_a_surrogate_pair_escape() -> None:
    """Garay U+10D50, written as the escape pair JSON uses for it, is caught (#103).

    Read one escape at a time, the pair is two surrogate halves (category Cs),
    neither of them unassigned, so the scalar they encode would pass unnoticed.
    """
    fixture = json.dumps({"keywords": [chr(GARAY_CAPITAL_A)]})
    pair = _escape(HIGH, LOW)
    expect(pair.lower() in fixture, f"{fixture} does not write the scalar as a surrogate-pair escape")
    for written in (fixture, fixture.replace(pair.lower(), pair)):
        found = _unassigned_scalars(written)
        expect(found == {"U+10D50"}, f"the scan found {sorted(found)} in {written}, expected ['U+10D50']")


def test_the_scan_reads_a_surrogate_escape_that_is_not_half_of_a_pair_on_its_own() -> None:
    """Only a high half directly followed by a low half is a pair; any other half stays a lone scalar."""
    cases = [
        (_escape(HIGH) + "x" + _escape(LOW), [HIGH, LOW]),
        (_escape(0xE9, LOW), [0xE9, LOW]),
        (_escape(LOW, HIGH), [LOW, HIGH]),
        (_escape(HIGH, HIGH, LOW), [HIGH, GARAY_CAPITAL_A]),
        (_escape(HIGH, LOW, LOW), [GARAY_CAPITAL_A, LOW]),
    ]
    for written, codes in cases:
        found = [ord(scalar) for scalar in _escaped_scalars(written)]
        expect(found == codes, f"{written} read as {[hex(c) for c in found]}, expected {[hex(c) for c in codes]}")


def test_the_scan_does_not_start_an_escape_at_an_escaped_backslash() -> None:
    """An escaped backslash, then ``uD803``, then a real low-surrogate escape, is no pair (#111).

    The text holds a literal backslash and the letters ``uD803``, then the lone
    scalar DD50. Read from the second backslash, the escape of the backslash
    and the next escape look like the pair for Garay U+10D50, which is not there.
    """
    written = json.dumps({"keywords": [BACKSLASH + "uD803" + chr(LOW)]})
    expect(BACKSLASH * 2 + "uD803" in written, f"{written} does not escape the backslash")
    found = _unassigned_scalars(written)
    expect(found == set(), f"the scan found {sorted(found)} in {written}, expected none")
    escaped = [ord(scalar) for scalar in _escaped_scalars(written)]
    expect(escaped == [LOW], f"{written} read as {[hex(code) for code in escaped]}, expected [{hex(LOW)}]")


def test_the_scan_reads_every_fixture_as_the_json_decoder_does() -> None:
    """The escaped scalars the scan finds are exactly those the decoder puts in the fixture's strings and keys.

    A scanned scalar the decoder does not produce is a phantom, such as a pair
    read across an escaped backslash; a decoded scalar that is neither literal
    in the text nor scanned is one the scan missed. A fixture the decoder
    rejects is still scanned as text, and only counted here.
    """
    compared: list[str] = []
    rejected: list[str] = []
    for path in sorted(FIXTURES.rglob("*.json")):
        written = path.read_text(encoding="utf-8")
        name = path.relative_to(FIXTURES).as_posix()
        try:
            document = json.loads(written.removeprefix(BYTE_ORDER_MARK))
        except ValueError:
            rejected.append(name)
            _unassigned_scalars(written)
            continue
        compared.append(name)
        _expect_the_scan_matches_the_decoder(name, written, document)
    expect(compared, f"no fixture was compared with the decoder; {len(rejected)} fell back to the text scan")
    phantom = json.dumps({"keywords": [BACKSLASH + "uD803" + chr(LOW)]})
    _expect_the_scan_matches_the_decoder("an escaped backslash before uD803", phantom, json.loads(phantom))


def test_the_deck_hooks_run_on_the_interpreter_whose_unicode_is_pinned() -> None:
    """The hooks name this interpreter, so the hook and the tests read text alike."""
    config = (ROOT / ".pre-commit-config.yaml").read_text(encoding="utf-8")
    hooked = re.findall(r"^ +language_version: (\S+)$", config, re.MULTILINE)
    running = f"python{sys.version_info.major}.{sys.version_info.minor}"
    expect(hooked == [running] * DECK_HOOKS, f"the deck hooks run on {hooked}, the tests on {running}")


def _unassigned_scalars(text: str) -> set[str]:
    """The scalars in a fixture's text, literal or escaped, that Python's Unicode version leaves unassigned."""
    return {f"U+{ord(scalar):04X}" for scalar in (*text, *_escaped_scalars(text)) if _unassigned(scalar)}


def _escaped_scalars(text: str) -> list[str]:
    r"""The scalars the text's ``\uXXXX`` escapes stand for, read as JSON reads them.

    A high-surrogate escape directly followed by a low-surrogate escape is one
    astral scalar: JSON writes Garay U+10D50 as the escape of D803 and then
    that of DD50. Read apart, the halves are two assigned Cs scalars and hide
    it (#103). Any other escape, a lone half included, is the one scalar it names.
    Every escape is read whole, so the backslash of an escaped backslash never
    starts a ``\u`` escape (#111).
    """
    units = [(match.start(), match.end(), int(match[1], 16)) for match in JSON_ESCAPE.finditer(text) if match[1]]
    scalars: list[str] = []
    index = 0
    while index < len(units):
        _, end, code = units[index]
        following = units[index + 1] if index + 1 < len(units) else None
        if code in HIGH_SURROGATES and following and following[0] == end and following[2] in LOW_SURROGATES:
            scalars.append(chr(0x10000 + ((code - 0xD800) << 10) + (following[2] - 0xDC00)))
            index += 2
        else:
            scalars.append(chr(code))
            index += 1
    return scalars


def _expect_the_scan_matches_the_decoder(name: str, written: str, document: object) -> None:
    """Fail unless the scan's escaped scalars are those, not literal in ``written``, that decoding it produced."""
    decoded = set().union(*(set(string) for string in _strings(document)))
    scanned = set(_escaped_scalars(written))
    phantoms = scanned - decoded
    missed = decoded - scanned - set(written) - SIMPLE_ESCAPES
    expect(not phantoms, f"{name}: the scan read {_codes(phantoms)}, which the decoder does not produce")
    expect(not missed, f"{name}: the decoder produced {_codes(missed)}, which the scan did not read")


def _strings(document: object) -> list[str]:
    """Every string in a decoded JSON document, object keys included."""
    if isinstance(document, str):
        return [document]
    if isinstance(document, dict):
        return [*document, *(string for value in document.values() for string in _strings(value))]
    if isinstance(document, list):
        return [string for value in document for string in _strings(value)]
    return []


def _codes(scalars: set[str]) -> list[str]:
    """Scalars as sorted U+ code points, for a message."""
    return sorted(f"U+{ord(scalar):04X}" for scalar in scalars)


def _escape(*codes: int) -> str:
    """The JSON escapes for these UTF-16 code units, one after another, in upper-case hex."""
    return "".join(f"{BACKSLASH}u{code:04X}" for code in codes)


def _unassigned(scalar: str) -> bool:
    """Whether the scalar has no character in Python's Unicode version (general category Cn)."""
    return unicodedata.category(scalar) == "Cn"
