"""Find every mutation the TarotCore mutation run makes to a Swift source file.

scripts/ci/mutation/run.py calls ``mutants`` on each file. This is a plain
text scan, not a Swift parser. It first blanks comments, strings and regex
literals, then looks for operators, literals, conditions and statements in what
is left. It relies on SwiftFormat's layout: a space on each side of a binary
operator, and one statement a line. A mutation that is not valid Swift does not
compile, and the run counts it as neither killed nor survived.
"""

from __future__ import annotations

import re
from bisect import bisect_right
from dataclasses import dataclass
from decimal import Decimal
from itertools import accumulate
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from collections.abc import Iterator

# What a masked string or regex literal is filled with: not a space, a word or an operator.
LITERAL = '"'
OPENERS = "([{"
CLOSERS = ")]}"
LONGEST_SHOWN = 80

NEGATED = {"==": "!=", "!=": "==", "<": ">=", "<=": ">", ">": "<=", ">=": "<"}
BOUNDARY = {"<": "<=", "<=": "<", ">": ">=", ">=": ">"}
LOGICAL = {"&&": "||", "||": "&&"}
ARITHMETIC = {"+": "-", "-": "+", "*": "/", "/": "*", "%": "*", "+=": "-=", "-=": "+=", "*=": "/=", "/=": "*="}
RANGE = {"...": "..<", "..<": "..."}
BINARY = {
    "negate-comparison": NEGATED,
    "move-boundary": BOUNDARY,
    "swap-logical": LOGICAL,
    "swap-arithmetic": ARITHMETIC,
    "swap-range": RANGE,
}
# `static func < (…)` declares the operator, so the scan leaves it alone.
BINARY_USE = re.compile(r"(?<=\s)(?<!func )([=!<>]=|[<>]|&&|\|\||[-+*/]=?|%|\.\.[.<])(?=\s)")
BOOLEAN = re.compile(r"\b(?:true|false)\b")
# Not $0, .0, an identifier's digits or a hexadecimal literal.
NUMBER = re.compile(r"(?<![\w.$])\d[\d_]*(?:\.\d[\d_]*)?(?!\w)")
NOT = re.compile(r"(?<![\w!])!(?=[\w$(])")
CONDITION = re.compile(r"\b(if|guard|while)\s")
BINDING = re.compile(r"(?:let|var|case)\b")
TERNARY = re.compile(r"(?<=\s)\?(?=\s)")
STATEMENT = re.compile(r"(?:(?:try|_ =) )?[\w.]+(?:\(| [-+*/]?= )")
NOT_A_CALL = re.compile(r"(?:let|var|return|throw|if|guard|for|while|switch|case|func|init|self\.init|subscript)\b")
EARLY_EXIT = re.compile(r"(?:return|throw|continue|break)\b")
IF_HEADER = re.compile(r"\s*(?:\} else )?(?:if\b|\} else \{|else \{)")
FUNCTION = re.compile(r"\bfunc [^\s(<]+(?:<[^>]*>)?\s*(?=\()")
PROPERTY = re.compile(r"\bvar \w+: ([^={\n]+) (?=\{)")
RETURNS = re.compile(r"\s*(?:throws(?:\(\w+\))? )?(?:-> ([^{\n]+?) )?(?=\{)")
# The value a replaced body returns, by the declared type.
DEFAULTS = {
    "Bool": {"return-true": "true", "return-false": "false"},
    "Int": {"return-zero": "0"},
    "Double": {"return-zero": "0"},
    "String": {"return-empty": LITERAL * 2},
}


@dataclass(frozen=True)
class Mutant:
    """One change to one file: ``source[start:end]`` becomes ``replacement``."""

    file: str
    line: int
    column: int
    operator: str
    start: int
    end: int
    original: str
    replacement: str

    @property
    def id(self) -> str:
        """The stable name: file, line, column and operator."""
        return f"{self.file}:{self.line}:{self.column}:{self.operator}"

    @property
    def change(self) -> str:
        """What it does, on one line, long code shortened."""
        texts = (" ".join(text.split()) for text in (self.original, self.replacement))
        before, after = (text if len(text) <= LONGEST_SHOWN else f"{text[:LONGEST_SHOWN]}…" for text in texts)
        return f"{before} -> {after or '(removed)'}"

    def apply(self, source: str) -> str:
        """The file with this one change made."""
        return source[: self.start] + self.replacement + source[self.end :]


def string_end(source: str, start: int) -> int:
    """The offset past the string literal that opens at ``start``, interpolations and raw strings included."""
    opening = re.compile(r'(#*)("""|")').match(source, start)
    if opening is None:
        message = f"no string literal at offset {start}"
        raise ValueError(message)
    hashes, quote = opening.groups()
    index = opening.end()
    while index < len(source):
        if source.startswith(quote + hashes, index):
            return index + len(quote + hashes)
        if source.startswith(f"\\{hashes}(", index):
            index = interpolation_end(source, index + len(hashes) + 2)
        elif source.startswith(f"\\{hashes}", index):
            index += len(hashes) + 2
        else:
            index += 1
    message = f"the string literal at offset {start} never closes"
    raise ValueError(message)


def interpolation_end(source: str, index: int) -> int:
    """The offset past the parenthesis that closes the interpolation whose content starts at ``index``."""
    depth = 1
    while depth:
        if source[index] == '"':
            index = string_end(source, index)
            continue
        depth += {"(": 1, ")": -1}.get(source[index], 0)
        index += 1
    return index


def comment_end(source: str, start: int) -> int:
    """The offset past the comment that opens at ``start``. Swift's block comments nest."""
    if source.startswith("//", start):
        end = source.find("\n", start)
        return len(source) if end < 0 else end
    depth, index = 0, start
    for token in re.compile(r"/\*|\*/").finditer(source, start):
        depth += 1 if token.group() == "/*" else -1
        index = token.end()
        if depth == 0:
            return index
    message = f"the comment at offset {start} never closes"
    raise ValueError(message)


def masked(source: str) -> str:
    """The source, same length and lines, with comments as spaces and string and regex literals as quotes."""
    token = re.compile(r'(?P<comment>//|/\*)|(?P<string>#*")|(?P<regex>(?<=[(\s,])/(?=[^\s/*])(?:\\.|[^/\\\n])+/)')
    parts, index = [], 0
    while match := token.search(source, index):
        parts.append(source[index : match.start()])
        if match["comment"]:
            end, fill = comment_end(source, match.start()), " "
        elif match["string"]:
            end, fill = string_end(source, match.start()), LITERAL
        else:
            end, fill = match.end(), LITERAL
        parts.append(re.sub(r"[^\n]", fill, source[match.start() : end]))
        index = end
    return "".join([*parts, source[index:]])


def stop(code: str, start: int, stops: str) -> int:
    """The first offset from ``start``, outside any bracket opened since, of a character in ``stops`` or a closer."""
    depth = 0
    for index in range(start, len(code)):
        character = code[index]
        if depth == 0 and (character in stops or character in CLOSERS):
            return index
        depth += (character in OPENERS) - (character in CLOSERS)
    return len(code)


def block_end(code: str, opening: int) -> int:
    """The offset of the bracket that closes the one at ``opening``."""
    return stop(code, opening + 1, "")


def enclosing(code: str, offset: int) -> int:
    """The offset of the innermost bracket open at ``offset``, or -1."""
    depth = 0
    for index in range(offset - 1, -1, -1):
        depth += (code[index] in CLOSERS) - (code[index] in OPENERS)
        if depth < 0:
            return index
    return -1


type Edit = tuple[str, int, int, str]


def token_edits(code: str) -> Iterator[Edit]:
    """Operators and literals, one token at a time."""
    for use in BINARY_USE.finditer(code):
        for operator, table in BINARY.items():
            if use[1] in table:
                yield operator, use.start(), use.end(), table[use[1]]
    for literal in BOOLEAN.finditer(code):
        yield "flip-boolean", literal.start(), literal.end(), "false" if literal.group() == "true" else "true"
    for literal in NUMBER.finditer(code):
        changed = str(Decimal(literal.group().replace("_", "")) + 1)
        yield "increment-number", literal.start(), literal.end(), changed
    for sign in NOT.finditer(code):
        yield "remove-not", sign.start(), sign.end(), ""


def condition_edits(code: str) -> Iterator[Edit]:
    """Each Boolean clause of an ``if``, ``guard`` or ``while``, negated.

    Skipped where another operator already makes the same change: a clause that
    is one comparison, or that starts with ``!``.
    """
    for keyword in CONDITION.finditer(code):
        start = keyword.end()
        while True:
            start += len(code[start:]) - len(code[start:].lstrip())
            end = stop(code, start, ",{")
            clause = re.sub(r"\s+else\s*$", "", code[start:end]).rstrip()
            compound = "&&" in clause or "||" in clause
            covered = not compound and (clause.startswith("!") or any(f" {sign} " in clause for sign in NEGATED))
            if clause and not covered and not BINDING.match(clause):
                yield "negate-condition", start, start + len(clause), f"!({{{start}:{start + len(clause)}}})"
            if code[end : end + 1] != ",":
                break
            start = end + 1


def ternary_edits(code: str) -> Iterator[Edit]:
    """The two branches of each ternary, swapped."""
    for mark in TERNARY.finditer(code):
        colon = mark.end()
        while not re.match(r"\s:\s", code[colon - 1 : colon + 2]):
            colon = stop(code, colon + 1, ":")
        end = stop(code, colon + 1, ",\n")
        first = (mark.end() + 1, len(code[:colon].rstrip()))
        second = (colon + 2, len(code[:end].rstrip()))
        spans = [f"{{{low}:{high}}}" for low, high in (second, first)]
        yield "swap-ternary", first[0], second[1], " : ".join(spans)


def statement_edits(code: str) -> Iterator[Edit]:
    """Calls and assignments that stand as a statement, and early exits from an ``if``, removed."""
    for line in re.finditer(r"^[ ]*(?=[\w_])", code, re.MULTILINE):
        start = line.end()
        opening = enclosing(code, start)
        if opening < 0 or code[opening] != "{":
            continue
        end = stop(code, start, "\n")
        while re.match(r"\n\s*(?:[.?:&|+*/]|- )", code[end:]):
            end = stop(code, end + 1, "\n")
        header = code[code.rfind("\n", 0, opening) + 1 : opening + 1]
        if EARLY_EXIT.match(code, start) and IF_HEADER.match(header):
            yield "remove-early-exit", start, end, ""
        elif STATEMENT.match(code, start) and not NOT_A_CALL.match(code, start):
            yield "remove-statement", start, end, ""


def body_edits(code: str) -> Iterator[Edit]:
    """Each function and computed property that returns a plain type, made to return a default at once."""
    bodies = [(match.end(), match[1]) for match in PROPERTY.finditer(code)]
    for function in FUNCTION.finditer(code):
        signature = RETURNS.match(code, block_end(code, function.end()) + 1)
        if signature:
            bodies.append((signature.end(), signature[1] or "Void"))
    for opening, declared in bodies:
        if declared == "Void":
            defaults = {"return-early": ""}
        elif declared.endswith("?"):
            defaults = {"return-nil": "nil"}
        elif declared.startswith("["):
            defaults = {"return-empty": "[:]" if ": " in declared else "[]"}
        else:
            defaults = DEFAULTS.get(declared, {})
        end = block_end(code, opening) + 1
        for operator, value in defaults.items():
            yield operator, opening, end, f"{{ return {value} }}" if value else "{}"


def filled(template: str, source: str) -> str:
    """The replacement text, with each ``{low:high}`` span copied from the unmasked source."""
    return re.sub(r"\{(\d+):(\d+)\}", lambda span: source[int(span[1]) : int(span[2])], template)


def mutants(file: str, source: str) -> list[Mutant]:
    """Every mutant of one file, in source order."""
    code = masked(source)
    line_starts = [0, *accumulate(len(line) for line in source.splitlines(keepends=True))]
    found = []
    for edits in (token_edits, condition_edits, ternary_edits, statement_edits, body_edits):
        for operator, start, end, template in edits(code):
            line = bisect_right(line_starts, start)
            column = start - line_starts[line - 1] + 1
            replacement = filled(template, source)
            found.append(Mutant(file, line, column, operator, start, end, source[start:end], replacement))
    return sorted(found, key=lambda mutant: (mutant.start, mutant.operator))
