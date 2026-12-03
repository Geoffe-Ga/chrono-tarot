"""The ``scripts/deck validate`` command: its output, exit codes and discovery."""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from typing import TYPE_CHECKING

from deck_tool.tests.support import (
    BASE_TEXT,
    BASE_TEXTS,
    DECKS,
    ROOT,
    USAGE_ERROR,
    VALID_PACK,
    copy_pack,
    expect,
    make_root,
    run,
)

if TYPE_CHECKING:
    from pathlib import Path

CLEAN = 0
VIOLATIONS = 1
# Far deeper than Python's recursion limit and Foundation's nesting limit of 512.
DEEP = 100_000
LINE = re.compile(r"^(?P<pack>[^:]+): (?P<rule>[a-z-]+): (?P<location>[^:]+): (?P<message>.+)$")


def test_the_valid_pack_is_clean() -> None:
    """A pack that breaks nothing prints nothing on stdout and exits 0."""
    code, lines, _ = run("validate", "--base", str(BASE_TEXT), str(VALID_PACK))
    expect(code == CLEAN, f"exit {code}, lines {lines}")
    expect(lines == [], f"unexpected output {lines}")


def test_every_violation_is_one_line_in_the_documented_format(tmp_path: Path) -> None:
    """All violations are reported, not only the first, one per line."""
    pack = copy_pack(VALID_PACK, tmp_path)
    (pack / "cards" / "major.05.heic").unlink()
    (pack / "thumbs" / "stray.png").write_bytes(b"")
    code, lines, _ = run("validate", "--base", str(BASE_TEXT), str(pack))
    expect(code == VIOLATIONS, f"exit {code}")
    parsed = [LINE.match(line) for line in lines]
    expect(all(parsed), f"a line breaks the format: {lines}")
    found = [(match["pack"], match["rule"], match["location"]) for match in parsed if match]
    expect(
        found
        == [
            ("fixture-deck", "missing-file", "cards/major.05.heic"),
            ("fixture-deck", "orphan-file", "thumbs/stray.png"),
        ],
        f"found {found}",
    )


def test_a_duplicate_key_is_rejected_even_though_json_allows_it(tmp_path: Path) -> None:
    """Swift keeps the first value of a repeated key and Python the last, so neither may decide."""
    pack = copy_pack(VALID_PACK, tmp_path)
    manifest = pack / "deck.json"
    manifest.write_text(manifest.read_text(encoding="utf-8").replace("{", '{\n  "schemaVersion": 2,', 1), "utf-8")
    code, lines, _ = run("validate", "--base", str(BASE_TEXT), str(pack))
    expect(code == VIOLATIONS, f"exit {code}")
    expect(
        lines == ["fixture-deck: duplicate-key: deck.json: a key appears twice in one object: schemaVersion"],
        f"{lines}",
    )


def test_canonically_equivalent_keys_are_duplicates(tmp_path: Path) -> None:
    """Swift's dictionaries treat U+00C5 and A + U+030A as one key, so they are a duplicate."""
    pack = copy_pack(VALID_PACK, tmp_path)
    manifest = pack / "deck.json"
    manifest.write_text(
        manifest.read_text(encoding="utf-8").replace('"cards": {', '"cards": {"\\u00c5": {}, "A\\u030a": {},', 1),
        "utf-8",
    )
    code, lines, _ = run("validate", "--base", str(BASE_TEXT), str(pack))
    expect(code == VIOLATIONS, f"exit {code}")
    expect([line.split(": ")[1] for line in lines] == ["duplicate-key"], f"{lines}")


def test_a_duplicate_key_in_the_base_text_is_rejected(tmp_path: Path) -> None:
    """The base text is read with the same strictness."""
    base = tmp_path / "base-text.json"
    base.write_text(BASE_TEXT.read_text(encoding="utf-8").replace("{", '{\n  "cards": {},', 1), "utf-8")
    code, lines, _ = run("validate", "--base", str(base), str(VALID_PACK))
    expect(code == VIOLATIONS, f"exit {code}")
    expect([line.split(": ")[1] for line in lines] == ["duplicate-key"], f"{lines}")


def test_malformed_json_is_a_violation_line_not_a_traceback(tmp_path: Path) -> None:
    """Text that is not JSON, JSON's non-standard constants, and nesting too deep to read are malformed."""
    pack = copy_pack(VALID_PACK, tmp_path)
    for text in ['{ "schemaVersion": 1, ', '{ "schemaVersion": NaN }', "[" * DEEP + "]" * DEEP]:
        (pack / "deck.json").write_text(text, "utf-8")
        code, lines, err = run("validate", "--base", str(BASE_TEXT), str(pack))
        expect(code == VIOLATIONS, f"{text[:20]!r}: exit {code}")
        expect(len(lines) == 1 and ": malformed: deck.json: " in lines[0], f"{text[:20]!r}: {lines}")
        expect("Traceback" not in err, err)


def test_a_byte_order_mark_is_read_past_as_swift_reads_past_it(tmp_path: Path) -> None:
    """Foundation's JSONDecoder skips a UTF-8 byte order mark, so the tool does too."""
    pack = copy_pack(VALID_PACK, tmp_path)
    manifest = pack / "deck.json"
    manifest.write_bytes(b"\xef\xbb\xbf" + manifest.read_bytes())
    code, lines, _ = run("validate", "--base", str(BASE_TEXT), str(pack))
    expect(code == CLEAN, f"exit {code}: {lines}")


def test_a_schema_that_refers_outside_itself_is_an_error_not_a_fetch_or_a_traceback(tmp_path: Path) -> None:
    """Offline: a remote $ref is never retrieved, and the failure is reported cleanly."""
    root = make_root(tmp_path)
    schema = root / "schemas" / "deck.schema.json"
    schema.write_text(
        schema.read_text(encoding="utf-8").replace(
            '"name": { "type": "string" }', '"name": { "$ref": "https://example.invalid/name.json" }'
        ),
        "utf-8",
    )
    code, lines, err = run("validate", "--base", str(BASE_TEXT), str(VALID_PACK), root=root)
    expect(code == USAGE_ERROR, f"exit {code}: {lines}")
    expect("example.invalid" in err and "Traceback" not in err, err)


def test_a_manifest_the_decoder_accepts_but_the_schema_rejects_is_still_reported(tmp_path: Path) -> None:
    """The schema is checked on its own, so a gap in the decoder cannot pass a bad manifest."""
    root = make_root(tmp_path)
    schema = root / "schemas" / "deck.schema.json"
    schema.write_text(
        schema.read_text(encoding="utf-8").replace('"name": { "type": "string" }', '"name": { "maxLength": 3 }'),
        "utf-8",
    )
    code, lines, _ = run("validate", "--base", str(BASE_TEXT), str(VALID_PACK), root=root)
    expect(code == VIOLATIONS, f"exit {code}")
    expect([line.split(": ")[1:3] for line in lines] == [["schema", "deck.json$.name"]], f"{lines}")


def test_usage_errors_exit_2() -> None:
    """No command, no pack, both a pack and --all, a missing pack, or a missing base text."""
    for argv in [
        (),
        ("validate",),
        ("validate", "--all", str(VALID_PACK)),
        ("validate", "--base", str(BASE_TEXT), str(DECKS / "no-such-pack")),
        ("validate", "--base", str(DECKS / "no-such-base.json"), str(VALID_PACK)),
    ]:
        code, _, err = run(*argv)
        expect(code == USAGE_ERROR, f"{argv}: exit {code}")
        expect("Traceback" not in err, err)


def test_all_checks_the_real_packs_and_the_valid_fixtures_but_never_an_invalid_one(tmp_path: Path) -> None:
    """--all finds Decks/*/ and every fixture pack not named invalid-*."""
    root = make_root(tmp_path)
    fixtures = root / DECKS.relative_to(ROOT)
    fixtures.mkdir(parents=True)
    copy_pack(VALID_PACK, fixtures)
    copy_pack(DECKS / "invalid-blank-title", fixtures)
    shutil.copytree(BASE_TEXT.parent, root / BASE_TEXT.parent.relative_to(ROOT))
    decks = root / "Decks"
    decks.mkdir()
    shutil.copy(BASE_TEXT, decks / "base-text.json")
    real = copy_pack(VALID_PACK, decks)
    real.rename(decks / "real-deck")
    (decks / "real-deck" / "cards" / "major.00.heic").unlink()
    code, lines, err = run("validate", "--all", root=root)
    expect(code == VIOLATIONS, f"exit {code}")
    expect(
        lines == ["real-deck: missing-file: cards/major.00.heic: the pack lacks this card image or thumbnail"],
        f"{lines}",
    )
    expect("2 packs" in err, f"the summary should count two packs: {err}")


def test_all_checks_the_development_packs_against_their_own_base_text(tmp_path: Path) -> None:
    """--all finds DevelopmentDecks/*/ and layers it on DevelopmentDecks/base-text.json, not Decks/'s."""
    root = make_root(tmp_path)
    development = root / "DevelopmentDecks"
    development.mkdir()
    shutil.copy(BASE_TEXTS / "invalid-missing-entry" / "base-text.json", development / "base-text.json")
    copy_pack(VALID_PACK, development).rename(development / "development")
    code, lines, err = run("validate", "--all", root=root)
    expect(code == VIOLATIONS, f"exit {code}")
    expect(
        lines == ["development: missing-base-text: major.05: the base text has no entry for this position"], f"{lines}"
    )
    expect("1 packs checked (development)" in err, err)


def test_all_fails_on_a_directory_in_development_decks_that_is_not_a_pack(tmp_path: Path) -> None:
    """A stray directory under DevelopmentDecks/ is reported, as one under Decks/ is."""
    root = make_root(tmp_path)
    development = root / "DevelopmentDecks"
    copy_pack(VALID_PACK, development)
    shutil.copy(BASE_TEXT, development / "base-text.json")
    (development / "half-made").mkdir()
    code, lines, err = run("validate", "--all", root=root)
    expect(code == VIOLATIONS, f"exit {code}: {lines}")
    expect("half-made" in err and "no deck.json" in err, err)


def test_all_fails_on_a_directory_in_decks_that_is_not_a_pack(tmp_path: Path) -> None:
    """A pack whose deck.json is missing or misnamed is reported, not skipped."""
    root = make_root(tmp_path)
    decks = root / "Decks"
    copy_pack(VALID_PACK, decks)
    shutil.copy(BASE_TEXT, decks / "base-text.json")
    (decks / "half-made" / "cards").mkdir(parents=True)
    code, lines, err = run("validate", "--all", root=root)
    expect(code == VIOLATIONS, f"exit {code}: {lines}")
    expect("half-made" in err and "no deck.json" in err, err)


def test_all_fails_when_it_finds_no_pack(tmp_path: Path) -> None:
    """A gate with nothing to check has not passed."""
    code, lines, err = run("validate", "--all", root=make_root(tmp_path))
    expect(code == VIOLATIONS, f"exit {code}")
    expect(lines == [], f"{lines}")
    expect("no deck packs found" in err, err)


def test_the_repository_packs_pass_with_all() -> None:
    """What the pre-commit hook runs passes on the committed tree."""
    code, lines, err = run("validate", "--all")
    expect(code == CLEAN, f"exit {code}: {lines} {err}")


def test_the_shim_runs_from_the_repository_root_with_a_relative_path() -> None:
    """``scripts/deck`` is executable and runs the tool (CLAUDE.md, Commands)."""
    shim = ROOT / "scripts" / "deck"
    expect(os.access(shim, os.X_OK), "scripts/deck is not executable")
    result = subprocess.run(  # The shim, with this interpreter, as the hook runs it.
        [sys.executable, "scripts/deck", "validate", "--all"],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    expect(result.returncode == CLEAN, f"exit {result.returncode}: {result.stdout} {result.stderr}")
