"""Tests for scripts/ci/mutation/operators.py, run by pytest from scripts/check-all.sh.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

# pytest puts scripts/ci, the directory above this test package, on sys.path.
from mutation import operators


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def changes(source: str) -> set[tuple[str, str]]:
    """Each mutant of ``source`` as its operator and the whole mutated text."""
    return {(mutant.operator, mutant.apply(source)) for mutant in operators.mutants("A.swift", source)}


def test_each_token_operator_makes_its_change() -> None:
    """Each operator changes exactly the text it names."""
    cases = [
        ("a == b", {("negate-comparison", "a != b")}),
        ("a < b", {("negate-comparison", "a >= b"), ("move-boundary", "a <= b")}),
        ("a && b", {("swap-logical", "a || b")}),
        ("a * b", {("swap-arithmetic", "a / b")}),
        ("a += b", {("swap-arithmetic", "a -= b")}),
        ("a ... b", {("swap-range", "a ..< b")}),
        ("let a = true", {("flip-boolean", "let a = false")}),
        ("let a = 9", {("increment-number", "let a = 10")}),
        ("let a = -0.040_45", {("increment-number", "let a = -1.04045")}),
        ("let a = !b", {("remove-not", "let a = b")}),
        ("let a = b ? c(1, d) : e", {("swap-ternary", "let a = b ? e : c(1, d)")}),
    ]
    for source, wanted in cases:
        found = changes(source)
        expect(wanted <= found, f"wanted {wanted}, got {found}")


def test_comments_strings_regexes_and_names_are_left_alone() -> None:
    """Nothing inside a comment, a string or a regex literal changes, nor a declaration or a generic type."""
    cases = [
        "// a == b, true, 1",
        "/* a == b /* nested */ true 1 */",
        'let a = "x == 1 && true"',
        'let a = "\\(b == c ? "1" : "true")"',
        'let a = #"1 " true"#',
        'let a = """\n  1 == true "quoted"\n  """',
        "let a = b(/[\\u{2018}1] == true/)",
        "static func < (lhs: Self, rhs: Self)",
        "a.map { $0.1 }",
        "let x: Set<Int>",
    ]
    for source in cases:
        expect(changes(source) == set(), f"expected none, got {changes(source)}")


def test_masking_keeps_every_offset_and_line() -> None:
    """The code after a string or a comment keeps its place."""
    source = 'a /* é\n */ "b\\("c")" d // e\nf'
    code = operators.masked(source)
    expect(len(code) == len(source), "the length changed")
    expect([len(line) for line in code.split("\n")] == [len(line) for line in source.split("\n")], "a line moved")
    expect(code.index("d") == source.index(" d ") + 1, f"the code moved: {code!r}")


def test_a_literal_that_never_closes_is_an_error() -> None:
    """The scan stops rather than guess where the code starts again."""
    cases = ['let a = "b', "/* a"]
    for source in cases:
        try:
            operators.masked(source)
        except ValueError as error:
            expect("never closes" in str(error), str(error))
        else:
            message = f"no error for {source!r}"
            raise AssertionError(message)


def test_conditions_are_negated_one_clause_at_a_time() -> None:
    """Bindings, comparisons and clauses that start with ``!`` are left to other operators."""
    source = "guard let a, a.isEmpty, b == c, !d, e || f else {\n}"
    negated = {text for operator, text in changes(source) if operator == "negate-condition"}
    wanted = {source.replace("a.isEmpty", "!(a.isEmpty)"), source.replace("e || f", "!(e || f)")}
    expect(negated == wanted, f"got {negated}")


def test_a_statement_is_removed_with_its_continuation_lines() -> None:
    """A call over several lines goes whole, and an argument is not a statement."""
    source = "func a() {\n  b += c\n    .map(\n      d(e),\n    )\n    .f()\n  let g = h()\n}\n"
    removed = {text for operator, text in changes(source) if operator == "remove-statement"}
    expect(removed == {"func a() {\n  \n  let g = h()\n}\n"}, f"got {removed}")


def test_an_early_exit_is_removed_from_an_if_and_not_from_a_guard() -> None:
    """A guard's body must leave the scope, so removing its exit can never compile."""
    source = "func a() {\n  if b {\n    return\n  }\n  guard c else {\n    return\n  }\n}\n"
    removed = {text for operator, text in changes(source) if operator == "remove-early-exit"}
    expect(removed == {source.replace("    return\n", "    \n", 1)}, f"got {removed}")


def test_a_body_is_replaced_by_the_defaults_of_its_type() -> None:
    """A type with no obvious default is left alone."""
    cases = [
        ("func a(b: Int = c(d)) throws(E) -> Bool", {"{ return true }", "{ return false }"}),
        ("func a<B: C>(_ b: B) -> [B]", {"{ return [] }"}),
        ("func a() -> [Int: Bool]", {"{ return [:] }"}),
        ("func a() -> Int?", {"{ return nil }"}),
        ("func a() throws", {"{}"}),
        ("func a() -> Other", set()),
        ("var a: String", {'{ return "" }'}),
    ]
    for header, bodies in cases:
        found = {text for operator, text in changes(f"{header} {{ x }}") if operator.startswith("return-")}
        expect(found == {f"{header} {body}" for body in bodies}, f"got {found}")


def test_ids_name_the_file_line_column_and_operator() -> None:
    """The id does not depend on the mutants before it, and no two are the same."""
    found = operators.mutants("A.swift", "let a = 1\nlet b = c < 2\n")
    wanted = [
        "A.swift:1:9:increment-number",
        "A.swift:2:11:move-boundary",
        "A.swift:2:11:negate-comparison",
        "A.swift:2:13:increment-number",
    ]
    expect([mutant.id for mutant in found] == wanted, f"got {[mutant.id for mutant in found]}")
    expect(found[1].change == "< -> <=", f"got {found[1].change}")
