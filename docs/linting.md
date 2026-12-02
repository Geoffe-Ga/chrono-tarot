# Lint standards

ChronoTarot's lint setup starts from WavelengthWatch's and tightens it. This page says what runs, why each choice was made, and how to change a rule.

## Running it

```bash
scripts/bootstrap.sh          # once per clone: virtualenv, git hooks, pinned tools
scripts/check-all.sh          # every check, exactly as CI runs it
scripts/lint-swift.sh --fix   # format Swift and apply the lint fixes that are safe
```

`scripts/check-all.sh` is the only gate. The pre-push hook and the CI job both call it, so a tree that passes on your machine passes in CI.

## The four rules behind the setup

1. **One severity.** SwiftLint runs with `--strict`, ruff and shellcheck fail on any finding, and the Swift compiler will treat warnings as errors. A warning that does not fail the build is a warning nobody reads.
2. **No suppressions.** No `swiftlint:disable`, `# noqa`, `# type: ignore`, or `shellcheck disable=`. Two checks enforce this: the SwiftLint rule `no_suppression_comments` for Swift, and the `no-suppressions` hook for Python, shell, YAML, and TOML. If a rule is wrong for the project, change the config in a pull request, where the change is reviewed and its reason is written down.
3. **Pinned tools.** Every tool has an exact version. Hooks are pinned to commit SHAs, and SwiftLint and SwiftFormat are downloaded with a SHA-256 check. Wrist Arcana installed the latest formatter from Homebrew and its CI broke in July 2026 on files nobody had touched.
4. **The lint rules are tested.** `scripts/lint/selftest.py` runs both Swift tools over fixtures and fails if a project rule stops firing, fires where it should not, or if a correctly formatted file trips the linter.

## What came from WavelengthWatch, and what changed

| Area | WavelengthWatch | ChronoTarot |
| --- | --- | --- |
| Hygiene hooks | `pre-commit-hooks` v6: YAML/TOML/JSON checks, private keys, whitespace, 250 KB file cap | Kept. Added merge-conflict, case-conflict, symlink, shebang, BOM, and submodule checks, and a block on committing to `main` |
| Secrets | `detect-secrets` with a baseline | Kept. The baseline is empty; checksum and commit-SHA pin lines are excluded by pattern, not by file, so a real secret in those files is still caught |
| SwiftFormat | 2-space indent, before-first wrapping, `--self init-only`, installed from Homebrew, skipped on Linux | Same base style. Pinned to 0.64.7, runs on Linux too, 120-column limit, file headers stripped, 30 more opt-in rules |
| SwiftLint | Not used | Added, `--strict`, every opt-in rule on, 17 project rules |
| Python | ruff (7 rule families), isort, bandit, mypy strict | ruff with every rule (`select = ["ALL"]`), which covers isort and bandit; mypy strict |
| Shell | Not linted | shellcheck with every optional check, and shfmt |
| Workflows | Not linted | actionlint, zizmor (pedantic), and JSON-schema validation |
| Prose | Not linted | typos and markdownlint |
| Commit messages | Conventional Commits by habit | Enforced by a `commit-msg` hook |
| Suppressions | Forbidden in prose (`CLAUDE.md`) | Forbidden by two checks |
| CI | Linters installed fresh each run; the watchOS test step retried once on failure | One script, pinned tools, no retries anywhere |

## Swift: who owns what

SwiftFormat owns layout. SwiftLint owns meaning. No rule is on in both, so the two never disagree; `.swiftlint.yml` lists each layout rule it turns off for that reason.

SwiftFormat's opt-in rules worth knowing:

- `organizeDeclarations` and `markTypes` sort each type's members and write the `// MARK:` comments. Wrist Arcana kept that order by hand.
- `preferSwiftTesting`, `preferStructSwiftTestingSuites`, and `noGuardInTests` keep unit tests in Swift Testing.
- Test names are raw identifiers, so a test reads as a sentence: ``func `draw saves to the journal`()``.

SwiftLint turns on every opt-in rule. The ones it turns off are grouped by reason in the config: layout, contradictory pairs, wrong for this codebase, and unused frameworks. Two are worth a note:

- `no_magic_numbers` is off because it also flags named constants built through a call, such as `static let revealDelay = Duration.milliseconds(500)`. Colour and type tokens are enforced by project rules instead.
- `sorted_enum_cases` is off because tarot order (arcana, suits, ranks) carries meaning.

Size budgets are deliberately small: 120 columns, 300-line files, 200-line types, 40-line functions, 30-line closures, cyclomatic complexity 8, five parameters.

### Project rules

Each rule bans one thing Wrist Arcana did and names the replacement.

| Rule | Bans | Use instead |
| --- | --- | --- |
| `no_suppression_comments` | `swiftlint:disable`, `swiftformat:disable` | Fix the cause, or change the config |
| `no_print` | `print`, `debugPrint`, `dump`, `NSLog` | `os.Logger` with a privacy level |
| `no_fatal_error` | `fatalError` | A typed error and a degraded state |
| `no_silent_try` | `try?` | Handle the error or let it propagate |
| `no_observable_object` | `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, `@EnvironmentObject` | `@Observable` |
| `no_unchecked_sendable` | `@unchecked Sendable`, `nonisolated(unsafe)`, `@preconcurrency import` | A genuinely `Sendable` type, or an actor |
| `no_dispatch_queue` | `DispatchQueue`, `OperationQueue`, locks | `async`/`await`, actors, task groups |
| `no_unstructured_sleep` | `Task.sleep` | An injected `Clock` |
| `no_wall_clock` | `Date()`, `Date.now`, `Calendar.current`, `Locale.current` outside `Live/` | The date and calendar passed in |
| `no_insecure_random` | `.random()`, `.randomElement()`, `.shuffled()` without `using:` | The injected `RandomNumberGenerator` |
| `no_networking` | `URLSession`, `AsyncImage`, `WCSession`, and friends | Nothing: the app is offline |
| `no_singletons` | `static let shared` | Build once in the composition root and inject |
| `no_any_view` | `AnyView` | `@ViewBuilder`, generics, `some View` |
| `no_legacy_previews` | `PreviewProvider` | `#Preview` |
| `no_hardcoded_colors` | `Color.purple`, `Color(red:…)` outside `DesignSystem/` | A colour token |
| `no_hardcoded_fonts` | `.system(size:)`, `Font.custom` outside `DesignSystem/` | A text style |
| `no_xctest_unit_tests` | `import XCTest` outside UI test targets | Swift Testing |

Three of these are what make the product claims true and testable: `no_networking` is the offline guarantee, `no_insecure_random` is the secure-draw guarantee, and `no_wall_clock` with `no_unstructured_sleep` is what lets the test suite run in zero time with no flakiness.

### SourceKit on Linux

SwiftLint's custom rules need SourceKit. A Mac has it, so there the pinned binary runs directly. On Linux, `scripts/tools/swiftlint.sh` always runs the same binary inside the pinned Swift image. With no Docker daemon it fails and says why; it never skips.

It ignores any Swift toolchain on the Linux host, deliberately. The first CI run failed because GitHub's `ubuntu-26.04` runner has Swift installed but lacks a library the SwiftLint release binary links against. The self-test now puts a decoy `swift` on the `PATH` to prove the host's toolchain cannot change the result.

## The Xcode project

`App/ChronoTarot.xcodeproj` is generated from `App/project.yml` ([ADR-0010](adr/0010-generate-the-xcode-project-with-pinned-xcodegen.md)), and three steps of `scripts/check-all.sh` guard it:

- `scripts/xcodeproj/check.py` reads the committed project with the Python standard library and checks what the spec requires of it: three targets, a watch-only watchOS 26.0 app that links `AppShell`, an iOS container with no sources that embeds the watch app (REL-9), bundle identifiers built from `App/Config/Identity.xcconfig`, a project format Xcode 16 and later read, and a shared scheme that never names the container (REL-11). It runs on Linux too.
- `scripts/xcodeproj/check_selftest.py` breaks a copy of the project in each of those ways and fails unless the checker reports every one, so the checker cannot quietly stop checking.
- `scripts/generate-project.sh --check` regenerates the project and fails if anything changed, which catches a hand edit or a `project.yml` change committed without its project. XcodeGen runs only on macOS, so on Linux this step prints `SKIPPED` and says why; the macOS CI job (#14) will enforce it in CI.

## Still to come with the Xcode project

These need build settings and CI jobs that later issues of the first epic add, so they are requirements in [the spec](SPEC.md#12-quality-engineering) for now:

- Swift 6 language mode, warnings as errors, and the stricter upcoming-feature flags.
- `swiftlint analyze` for the four analyzer rules (unused imports and declarations), which need a compiler log.
- The macOS build-and-test job, and tests in the gate.

## Changing a rule

1. Edit the config and say why in the pull request.
2. If it is a Swift project rule, add or update a fixture line in `scripts/lint/fixtures/` tagged `// expect: rule_name`.
3. Run `scripts/check-all.sh`.

To upgrade a tool, change its version and checksums in `scripts/tools/versions.env` (or run `pre-commit autoupdate --freeze` for hooks) and fix what the new version finds in the same pull request.
