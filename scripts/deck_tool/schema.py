"""Checking a manifest against ``schemas/deck.schema.json``, the contract (TOOL-3).

Offline: the validator gets an empty ``referencing.Registry``, which retrieves
nothing, so a ``$ref`` outside the schema fails instead of fetching a URL.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import TYPE_CHECKING

from jsonschema.exceptions import SchemaError
from jsonschema.validators import validator_for
from referencing import Registry
from referencing.exceptions import Unresolvable

from deck_tool.rules import Rule, Violation

if TYPE_CHECKING:
    from deck_tool.document import JSON

SCHEMA = Path(__file__).resolve().parents[2] / "schemas" / "deck.schema.json"


class SchemaUnusableError(Exception):
    """The schema itself cannot be used: not JSON, not a schema, or a ``$ref`` that leaves it."""


def schema_violations(document: JSON, schema_path: Path = SCHEMA) -> list[Violation]:
    """Every way ``document`` breaks the schema, in document order.

    Raises ``SchemaUnusableError`` if the schema cannot be used.
    """
    try:
        schema = json.loads(schema_path.read_text(encoding="utf-8"))
        validator_class = validator_for(schema)
        validator_class.check_schema(schema)
        validator = validator_class(schema, registry=Registry())
        errors = sorted(validator.iter_errors(document), key=lambda error: (error.json_path, error.message))
    except (json.JSONDecodeError, SchemaError, Unresolvable) as error:
        message = f"{schema_path}: {error}"
        raise SchemaUnusableError(message) from error
    return [Violation(Rule.SCHEMA, f"deck.json{error.json_path}", error.message) for error in errors]
