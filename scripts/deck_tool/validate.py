"""``validate``: check one deck pack against the schema and docs/SPEC.md 8.5 (TOOL-1).

A pack is a directory holding ``deck.json``, ``cards/`` and ``thumbs/``. It is
read, never written.
"""

from __future__ import annotations

from typing import TYPE_CHECKING

from deck_tool import checks, document, manifest, schema
from deck_tool.rules import DecodeError, Violation

if TYPE_CHECKING:
    from pathlib import Path

    from deck_tool.document import JSON


def read_document(path: Path) -> JSON:
    """A JSON file, parsed strictly. Raises ``DecodeError`` and ``OSError``."""
    return document.parse(path.read_bytes())


def pack_files(pack: Path) -> frozenset[str]:
    """The pack's regular files, as paths relative to it, such as ``cards/major.00.heic``."""
    return frozenset(path.relative_to(pack).as_posix() for path in pack.rglob("*") if path.is_file())


def validate_pack(
    pack: Path,
    base_text: Path,
    files: frozenset[str] | None = None,
    schema_path: Path = schema.SCHEMA,
) -> list[Violation]:
    """Every violation of ``pack`` layered on ``base_text``; empty when it passes.

    A manifest or base text that does not decode is reported by its first
    failure alone, as TarotCore reports it: the rules need what decoding
    yields. ``files`` stands in for the pack's own listing when given.
    Raises ``OSError`` if a file cannot be read.
    """
    try:
        parsed = read_document(pack / checks.MANIFEST)
        decoded = manifest.decode_manifest(parsed)
    except DecodeError as error:
        return [error.at(checks.MANIFEST)]
    found = schema.schema_violations(parsed, schema_path)
    try:
        base = manifest.decode_base_text(read_document(base_text))
    except DecodeError as error:
        return [*found, error.at(base_text.name)]
    return found + checks.violations(decoded, base, pack_files(pack) if files is None else files)
