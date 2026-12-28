# Lint standards

ChronoTarot's lint setup starts from WavelengthWatch's and tightens it. This page says what runs, why each choice was made, and how to change a rule.

## Running it

```bash
scripts/bootstrap.sh          # once per clone: virtualenv, git hooks, pinned tools
scripts/check-all.sh          # every check, exactly as CI runs it
scripts/strict-build.sh --changed  # before the gate: unused imports in the changed Swift files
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
| SwiftFormat | 2-space indent, before-first wrapping, `--self init-only`, installed from Homebrew, skipped on Linux | Same base style. Pinned to 0.64.8, runs on Linux too, 120-column limit, file headers stripped, 30 more opt-in rules |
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

- `organizeDeclarations` and `markTypes` sort each type's members and write the `// MARK:` comments. Wrist Arcana kept that order by hand. `organizeDeclarations` is the costliest rule here (about 0.2 to 0.5 s of CPU on the largest models), so the pin stays at 0.64.8 or later: SwiftFormat aborts a rule that overruns its budget of 1 s plus 1 ms per token, 0.64.7 measured that budget on the wall clock and failed intermittently on a busy CI runner (#197), and 0.64.8 measures the rule's own CPU time.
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
| `no_standard_defaults` | `UserDefaults.standard`, `UserDefaults()`, `@AppStorage`, `kCFPreferencesCurrentApplication`, and `.standard` passed, assigned or returned as the defaults, outside `Sources/AppShell/Live/` | The defaults passed in: `DefaultsSettingsStore(defaults:)`, built in `Live/` ([ADR-0020](adr/0020-settings-live-in-their-own-module.md)) |
| `no_insecure_random` | `.random()`, `.randomElement()`, `.shuffled()` without `using:` | The injected `RandomNumberGenerator` |
| `no_networking` | `URLSession`, `AsyncImage`, `WCSession`, and friends | Nothing: the app is offline |
| `no_singletons` | `static let shared` | Build once in the composition root and inject |
| `no_any_view` | `AnyView` | `@ViewBuilder`, generics, `some View` |
| `no_legacy_previews` | `PreviewProvider` | `#Preview` |
| `no_hardcoded_colors` | `Color.purple`, `Color(red:…)` outside `DesignSystem/` | A colour token |
| `no_hardcoded_fonts` | `.system(size:)`, `Font.custom` outside `DesignSystem/` | A text style |
| `no_literal_haptics` | A literal haptic outside `Sources/DesignSystem/`: `SensoryFeedback.…`, `.sensoryFeedback(.…)` or a ternary of literals in its first argument, a closure form that returns a literal, a `SensoryFeedback` declared as a literal, `WKHapticType`, and `.play(.…)` | A `Haptics` token: `.sensoryFeedback(Haptics.draw, trigger:)` (DS-7) |
| `no_xctest_unit_tests` | `import XCTest` outside UI test targets | Swift Testing |

Three of these are what make the product claims true and testable: `no_networking` is the offline guarantee, `no_insecure_random` is the secure-draw guarantee, and `no_wall_clock` with `no_unstructured_sleep` is what lets the test suite run in zero time with no flakiness.

The exclusions name one folder each, from `Sources/`: `Sources/AppShell/Live/` for the defaults and `Sources/DesignSystem/` for the haptics. A folder of the same name inside another module, such as `Sources/DrawFeature/Live/`, is not excluded, and a fixture proves it (#143). The older rules `no_wall_clock`, `no_hardcoded_colors` and `no_hardcoded_fonts` still exclude any `Live/` or `DesignSystem/` folder.

### What the defaults and haptics rules cannot see

These two rules read text, not types, so some uses get past them. Each case below needs type information to catch, and a regex broad enough to catch it would fire on legitimate code. Review catches them instead (#143).

- **`no_standard_defaults`**
  - A bare `.standard` assigned to a variable not named `defaults` (`store = .standard`), or passed to a parameter not named `defaults`. Many types have a `.standard`, `ColorSchemeContrast.standard` among them.
  - `CFPreferences` calls that name the app's own bundle identifier rather than `kCFPreferencesCurrentApplication`.
- **`no_literal_haptics`**
  - A literal whose type is not written on the same line: a helper `func ding(_ feedback: SensoryFeedback)` called as `ding(.success)`, or a stored literal played on a later line.
  - A literal in a collection, such as `[SensoryFeedback] = [.success]`.
  - A ternary of literals whose condition holds a string, in the first argument or in a declaration: `.sensoryFeedback(String(x) == "1" ? .success : .error, trigger:)`, or `let f: SensoryFeedback = s == "a" ? .success : .error`. The match spans the string, so it is dropped.
  - A `switch` in the closure form, such as `{ _, new in switch new { case 1: .success default: nil } }`. `case 1:` has no space before its colon, so it does not read as a ternary branch.
  - The type spelled `Optional<SensoryFeedback>`, as in `let f: Optional<SensoryFeedback> = .success`.
  - A closure-form body that returns a literal after a nested `{ … }`, or whose match would span a comment or a string. A match that spans prose is dropped, like every match the `prose` kinds exclude.
  - A device held in a variable and played with a haptic held in another variable (`device.play(haptic)`). `device.play(.click)` is caught, because `.play(.…)` with a literal argument is.

`no_literal_haptics` fires on `.play(.…)` of any type, not only `WKInterfaceDevice`. Nothing else in the app has a `play(_:)` that takes an argument; if something does, name its argument's type at the call.

In the closure form the rule reads as the haptic only the value after `in` or `return`, or a branch of a ternary or `??`. So `{ _, new in new == .done ? Haptics.draw : nil }` passes: `.done` is compared, not returned.

### Words outside a String Catalog

Every word the app shows or speaks comes from its module's String Catalog (NFR-7, [ADR-0019](adr/0019-each-package-module-has-its-own-string-catalog.md)). Two tests in the package hold it there, in `scripts/test-package.sh` and on the watch legs, and neither is a lint rule:

- Each module's copy tests, such as `SettingsCopyTests`, hold the catalog to the keys the module's copy type names, in both directions.
- `CatalogRuleTests` reads the code the app ships, `Live/` and the two app targets included, and fails on a string literal that would be shown as written: one with a letter in it among the arguments of a call such as `Text`, `Button` or `accessibilityLabel`, `verbatim:` included; a localized string resource whose key is not in the catalog; and any literal of two words or more that is not in the log or in an App Shortcut's phrases. `#if DEBUG` branches and `#Preview`s are left out.

It reads text, not types. So a single word handed to a view through a constant or a function of the app's own (`let title = "Settings"`, then `Text(verbatim: title)`) gets past it. Review catches that.

### SourceKit on Linux

SwiftLint's custom rules need SourceKit. A Mac has it, so there the pinned binary runs directly. On Linux, `scripts/tools/swiftlint.sh` always runs the same binary inside the pinned Swift image. With no Docker daemon it fails and says why; it never skips.

It ignores any Swift toolchain on the Linux host, deliberately. The first CI run failed because GitHub's `ubuntu-26.04` runner has Swift installed but lacks a library the SwiftLint release binary links against. The self-test now puts a decoy `swift` on the `PATH` to prove the host's toolchain cannot change the result.

## Shell

shellcheck runs with every optional check on and fails on any finding, `info` included. It also checks the `run:` blocks in the workflows, through actionlint. `.pre-commit-config.yaml` pins it twice, as the hook's `rev` and as actionlint's `shellcheck-py`; change both together.

Bash turns `set -e` off inside a command substitution, so in `x="$(f)"` a command that fails in the middle of the function `f` is passed over and `f` carries on. A script calls its own functions as `x="$(set -e && f)"`, which stops `f` at the first failure and then stops the script. shellcheck enforces this (SC2311). `shopt -s inherit_errexit` would do it once per script, but it needs bash 4.4, and these scripts also run under macOS's `/bin/bash`, which is 3.2.

Keep `local x` and `x="$(set -e && f)"` on separate lines: `local x="$(...)"` returns `local`'s own status and hides the failure.

## The Xcode project

`App/ChronoTarot.xcodeproj` is generated from `App/project.yml` ([ADR-0010](adr/0010-generate-the-xcode-project-with-pinned-xcodegen.md)), and three steps of `scripts/check-all.sh` guard it:

- `scripts/xcodeproj/check.py` reads the committed project with the Python standard library and checks what the spec requires of it: six targets, a watch-only watchOS 26.0 app that links `AppShell`, an iOS container with no sources and no build phase but the one that embeds the watch app (REL-9), bundle identifiers built from `App/Config/Identity.xcconfig`, a project format Xcode 16 and later read, and a shared scheme that never names the container (REL-11). It also checks the compiler settings (QE-1 to QE-4). Every configuration must be based on `App/Config/Project.xcconfig`, and the xcconfig files must set Swift 6 language mode, warnings as errors and the three upcoming features. The project file must not set any of these. No file may set the settings that could undo them: `OTHER_SWIFT_FLAGS`, `SWIFT_SUPPRESS_WARNINGS`, `SWIFT_WARNINGS_AS_WARNINGS_GROUPS`, `ASSETCATALOG_WARNINGS` (which would silence the asset catalog compiler) and `GCC_WARN_INHIBIT_ALL_WARNINGS`. The one exception is `StoreKitTests`, which must set `OTHER_SWIFT_FLAGS` to the one value [ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md) records or not at all. No target may have an xcconfig of its own. No target or scheme of the app may hold the StoreKit tests, their host or `App/Products.storekit`, and that file must sell exactly the products the premium packs' manifests name. It runs on Linux too.
- `scripts/xcodeproj/check_selftest.py` breaks a copy of the project in each of those ways and fails unless the checker reports every one, so the checker cannot quietly stop checking.
- `scripts/generate-project.sh --check` regenerates the project and fails if anything changed, which catches a hand edit or a `project.yml` change committed without its project. XcodeGen runs only on macOS, so on Linux this step prints `SKIPPED` and says why; CI's "Strict build (watchOS 27)" job runs it on macOS on every pull request.

## The strict compiler settings

Swift 6 language mode, warnings as errors and the three stricter upcoming features ([the spec](SPEC.md#122-compiler), QE-1 to QE-3) are set twice: once in `App/Config/Compiler.xcconfig` for the app's targets, and once in `Packages/ChronoTarotKit/Package.swift`, where one `strict` array of `swiftSettings` goes to every target, tests included. A local package takes its settings from its manifest, never from the app's xcconfig. Three things hold them in place:

- `scripts/xcodeproj/check.py` fails if the xcconfig files stop setting them, or if the project file sets them (QE-4).
- `scripts/strict-build.sh` builds every Swift file from clean: the watch scheme for testing, and the package's tests for macOS. It then fails on any of these:
  - The build reported a warning from any tool. The asset and string catalog compilers have no warnings-as-errors setting (QE-2), so this check is how their warnings fail the build.
  - A Swift module was compiled without `-swift-version 6`, `-warnings-as-errors` or one of the three `-enable-upcoming-feature` flags, or with any language mode but 6 anywhere in its arguments. `Package.swift` may not use `unsafeFlags`, which could pass such a flag.
  - `swiftlint analyze`, run on the build's compiler log, found anything, or analyzed fewer files than the repository has, or that log holds a compile error, which would leave SourceKit nothing to analyse in that code (#161), or analyze printed an `error:` line that is not known SourceKit noise (#165). It runs the four analyzer rules: unused imports and declarations, `capture_variable` and `typesafe_array_init`.
- `scripts/ci/strict_build.py` does the checking, and `scripts/ci/tests/test_strict_build.py` tests it.

On Xcode 26, `swiftlint analyze` prints `CardFrame.swift:39:58: error: value of type 'GeometryProxy' has no member 'concentricCornerRadii'` and `source location isn't inside this buffer`, then finds nothing and passes. Neither line is a compile error, and no file is skipped. The `unused_import` rule asks SourceKit about every reference in a file, inside inactive `#if` blocks too, and SourceKit type-checks the watchOS 27 call inside the block that ADR-0017's guard switches off. The SDK plays no part: a `#if false` there prints the same line. An unused private function or an unused import planted in `CardFrame.swift` is still reported (re: #161).

The strict build fails on any other `error:` line in analyze's output and names it (#165). The known line is the one entry in `KNOWN_ANALYZE_ERRORS` in `scripts/ci/strict_build.py`, keyed to its file, line and column, and message, so a new error in `CardFrame.swift`, or the same message anywhere else, still fails. The entry goes when the `compiler(>=6.4)` guard does. If the call moves, the step fails and names its new position. The "buffer" lines hold no `error:` and need no entry.

`swiftlint analyze` can crash SourceKit (a segfault, exit 139) on a test file that holds a `@Test` suite and a second declaration, such as a probe type beside the suite. It happened with a `@MainActor` suite and a probe store in `SettingsModelTests.swift` (re: #141). Give each test double a file of its own, as `ProbeSettingsStore.swift` and `HeldSettingsStore.swift` have. It also crashed every time on a test double that called `#require` in an actor's `init` (`SwitchingDrawService.swift`, #43), and stopped when a plain `guard` that throws took its place. The last line of `.build/strict/analyze-declarations.txt` or `.build/strict/analyze-imports.txt` names the file; the step prints it.

### Before the gate: the changed files only

`unused_import` is an analyzer rule, so the gate reports it only in the strict build, after the package tests. `scripts/strict-build.sh --changed` runs the analyzer rules on the Swift files that differ from the merge base with `origin/main`: committed, staged, unstaged and new ones, not deleted ones (#231). Run it before the gate. It is a quick look and replaces nothing: the gate and CI still run the whole strict build.

Measured on 2026-12-24 on a 10-core Mac with 16 GB, Xcode 26.3, no gate running, one run each:

| Run | Time |
| --- | --- |
| Cold: no `.build/changed`, 1 changed file | 60 s |
| Warm: nothing to build | 5 s |
| Warm: 1 test file edited | 6 s |
| Warm: a public type added to TarotCore, which every module above it recompiles for | 38 s |
| Warm: 20 test files edited | 48 s |

A gate run on the same day reached the full step's `swiftlint analyze` 4 min 21 s after it started, and that took another 2 min 9 s. Other builds shared the Mac for part of it.

What it does differently from the full step, and why:

- **It makes its own compiler log.** The full step's `build.log` cannot be used again: it names file lists inside the DerivedData that step deletes, and SwiftLint then analyzes 0 files and exits 0. So it builds the watch scheme, with the full step's command, into `.build/changed` and keeps the DerivedData there, about 1.5 GB. Delete `.build/changed` to have the space back. The watch scheme alone compiles every Swift file. An incremental build logs only the modules it compiled, so `scripts/ci/changed_files.py` keeps each module's last commands.
- **It leaves out `unused_declaration`.** That rule looks for uses in the files it is given, so on a few files it reports declarations the others use. `capture_variable` runs, but knows only the variables declared in the changed files. The full step can therefore still fail after a clean run here.
- **It fails when it analyzed nothing.** SwiftLint exits 0 when it has no compiler command for a file. So the command fails when no Swift file changed, when a changed file is in no compiler command or changed after the build that last compiled it began, when SwiftLint crashed or printed no summary, and when it analyzed fewer files than changed. Its output goes through the full step's check, so the known `CardFrame.swift` line passes and any other `error:` line fails.

`scripts/ci/tests/test_changed_files.py` tests all of this, the shell script included.

The strict build runs whole in `scripts/check-all.sh` on a Mac. CI runs it on Xcode 27 in two jobs, a part in each ([ADR-0041](adr/0041-split-the-strict-build-by-platform-and-analyze-by-rule.md)): `--part watch` in "Strict build (watchOS 27)", with all of `swiftlint analyze`, and `--part package` in "Package tests and strict build (macOS)". Analyze runs as two processes side by side, split by rule: `unused_import` in one, the other three rules in the other, each over every file. `scripts/ci/tests/test_strict_build_parts.py` tests the parts, and fails if an analyzer rule is in neither process.

## Deck packs

Three hooks check deck packs (docs/SPEC.md 8.3, 8.4 and 8.5):

- `check-jsonschema` checks each committed `deck.json` against `schemas/deck.schema.json`, and `check-metaschema` checks the schema itself.
- `deck-validate` runs `scripts/deck validate --all`: every pack under `Decks/` and `DevelopmentDecks/`, and every fixture pack not named `invalid-*`, against the schema and every rule of section 8.5. It runs when anything under `Decks/`, the fixtures, the schema or the tool changes, and checks whole packs, so an added or deleted image is caught as surely as a changed `deck.json`. It fails if it finds no pack, so it cannot pass by checking nothing. It rejects a key repeated in one JSON object: Swift's decoder keeps the first value and Python's the last, so neither may decide.
- `deck-budget` runs `scripts/deck budget --all` over the same packs: card images average at most 60 KB, thumbnails at most 6 KB, a pack at most 5.2 MB, in decimal bytes (DATA-2). It also fails if it finds no pack. Until Epic 2 commits real art (#25), `Decks/` holds no pack, so it measures only the fixture packs, whose images are empty placeholders: it passes trivially until then. Neither deck hook installs Pillow or pillow-heif: only `build` imports them, and it is not run by any hook. Hidden directories, such as the `.<pack>.build-*` staging copy a killed build leaves, are skipped.

TarotCore and the tool read text by one definition, scalar by scalar, so neither depends on the other language's string semantics:

- **White space** is a Unicode scalar with the White_Space property: the 25 code points listed under `whiteSpace` in `expectations.json`. Swift tests `Unicode.Scalar.Properties.isWhitespace` against that list over every scalar. Python tests its constant against it. Python's `str.isspace` counts U+001C to U+001F, so the tool doesn't use it.
- **Blank** text is text whose every scalar is white space; empty text is blank. A space followed by a combining mark is not blank.
- A keyword's **words** are its runs of scalars between white space.
- Two keywords **repeat** when their identities match. The identity is the words joined by one space, then each scalar lowercased by its full Unicode mapping with no context (a final capital sigma becomes σ, never ς), then put in NFC.
- **Object keys** are sorted, and compared for duplicates, by their NFC form, as Swift sorts and compares strings. A position key is checked before its body.
- **JSON text** may begin with a UTF-8 byte order mark, which is skipped. A `\uD800`-style escape that leaves a surrogate unpaired is malformed, and so is nesting too deep to read. The `fix-byte-order-marker` hook skips that one fixture file, `byte-order-mark/base-text.json`, and nothing else.

Both languages take these properties from their own copy of the Unicode Character Database, so the version matters:

- **Python** uses `unicodedata`, which is fixed by the interpreter: Python 3.13 has Unicode 15.1.0. `expectations.json` records that version as `unicodeVersion`. The deck tool's tests fail if `unicodedata.unidata_version` differs, if a fixture holds a scalar Unicode 15.1 leaves unassigned, or if the two deck hooks stop naming `language_version: python3.13`, the interpreter the tests run on. CI's static checks run on Python 3.13 too. Moving to a newer Python means changing `unicodeVersion`, the hooks, CI, `scripts/bootstrap.sh`, `requires-python` in `pyproject.toml` and the README together, and, in their own PR because they are lint settings, ruff's `target-version` and mypy's `python_version` in `pyproject.toml`. Left behind, those targets let through code the interpreter rejects: mypy at 3.12 passes `import pipes`, which Python 3.13 removed (#103).
- **Swift** uses the Unicode data of the Swift runtime, which ships with the OS: Unicode 16.0 under Swift 6.2 on macOS 15, measured with `Unicode.Scalar.Properties.age`. The Swift tests fail if the runtime is older than `unicodeVersion`; a newer one is expected.
- **The gap.** A scalar first assigned after Unicode 15.1 is unassigned to the tool, so it has no lowercase mapping there, while the app lowercases it. The keywords `Ɤ` and `ɤ` (U+A7CB, U+0264), or a Garay capital and small letter (U+10D50, U+10D70), pass `scripts/deck validate` and fail TarotCore as a repeated keyword. No fixture uses such a scalar, literally or as a JSON escape (a surrogate-pair escape included, #103), and a test keeps it that way, so the parity tests compare only what both versions agree on.

The tool names each failure by the rule identifier TarotCore uses (`DeckDecodingError.rule`, `DeckViolation.rule`). `Packages/ChronoTarotKit/Tests/TarotCoreTests/Fixtures/expectations.json` lists the identifiers each fixture breaks, and the Swift tests and `scripts/deck_tool/tests` both check against it, so the app and the tool cannot disagree about a fixture without a test failing. The deck hooks' `jsonschema` pin matches `requirements-dev.txt`, and so do the `mypy` hook's `pillow` and `pillow-heif`; a test fails if they differ, because Dependabot bumps the requirements file but not the hooks ([ADR-0015](adr/0015-encode-deck-images-with-pinned-pillow-heif.md)).

## Tests in the gate and in CI

`scripts/check-all.sh` runs the static checks everywhere, and on a Mac it also builds and tests the app:

| Step | Linux | macOS |
| --- | --- | --- |
| Static checks and the self-tests (lint rules, Xcode project checker, `scripts/ci/scripts_selftest.py`) | yes | yes |
| `scripts/ci/settings_pins.py`: every `Setting` case is pinned off (`NO`) and every `SettingList` case empty and every `SettingChoice` case unset (`()`) in the UI tests' `XCUIApplication.settingsOff`, and every pin names a case ([ADR-0020](adr/0020-settings-live-in-their-own-module.md), [ADR-0022](adr/0022-list-settings-sit-beside-the-bool-settings.md), [ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)) | yes | yes |
| `scripts/generate-project.sh --check` | prints `SKIPPED` | yes |
| `pytest scripts/ci/tests`: the coverage gate, the strict build checks, the archive guard and the settings pins, against committed or generated fixtures | yes | yes |
| `pytest scripts/deck_tool/tests`: `scripts/deck validate` against every deck and base-text fixture; `build` and `budget` against scans and packs generated in a temporary directory; their output and exit codes | yes | yes |
| `scripts/test-package.sh`: `swift test` for ChronoTarotKit on the Mac host, then the coverage thresholds of the spec's section 12.3, per module (`scripts/ci/coverage_gate.py`) | not run, and says so | yes |
| `scripts/strict-build.sh`: a clean build with no warnings, the strict compiler flags on every module, and `swiftlint analyze` | not run, and says so | yes |
| `scripts/test-watch.sh 26` and `scripts/test-watch.sh 27`: build the watch app and run the watch scheme's tests, the UI tests and every ChronoTarotKit test target, on a watchOS 26 and a watchOS 27 simulator | not run, and says so | yes |
| `scripts/test-watch.sh 26 --store-tests`: build the StoreKit tests and their host app, and run them on the watchOS 26 simulator. With `27` it refuses, because Apple's test store does not work there, and the gate prints `NOT RUN` ([#253](https://github.com/Geoffe-Ga/chrono-tarot/issues/253), [ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md)) | not run, and says so | yes |

On Linux the gate stays static and prints `NOT RUN` for the tests and the archive. The `NOT RUN` lines come before the verdict, and the verdict, the last line, names what did not run (`scripts/ci/gate-verdict.sh`). CI runs them in its own jobs, and `scripts/test-package.sh` runs the domain tests on Linux in Docker if you want them there.

CI (`.github/workflows/ci.yml`) has nine jobs, none of which retries, sleeps or continues on error (QE-11):

- **Static checks** (`ubuntu-latest`): `scripts/check-all.sh`.
- **Domain tests** (`ubuntu-latest`): `scripts/test-package.sh`, which runs `swift test` inside the pinned Swift image. Where SwiftUI cannot be imported, `Package.swift` declares only TarotCore, so nothing that needs SwiftUI, SwiftData or StoreKit is built. SwiftPM builds every declared test target into one bundle, which is why `--filter` alone would not do.
- **Strict build (watchOS 27)** (`xcode-27`, Xcode 27.2 pinned with `DEVELOPER_DIR`): `scripts/generate-project.sh --check` and `scripts/strict-build.sh --part watch`.
- **Package tests and strict build (macOS)** (`xcode-27`, Xcode 27.2 pinned): `scripts/test-package.sh` and `scripts/strict-build.sh --part package`, which ran in the job above until it reached 28 minutes ([ADR-0041](adr/0041-split-the-strict-build-by-platform-and-analyze-by-rule.md)). `scripts/test-package.sh` runs the package's unit tests on the Mac host for one reason: `swift test --enable-code-coverage` writes the report the coverage gate reads. It runs in this job only.
- **Build for testing (watchOS 27)** (`xcode-27`, Xcode 27.2 pinned): `scripts/watch-sim.sh build-for-testing`, as for watchOS 26, and the job hands the build products, packed in a tar, to the next job.
- **Test (watchOS 27)** (`xcode-27`, Xcode 27.2 pinned): `scripts/test-watch.sh 27 --package-tests` builds and runs the package's test targets with Xcode 27.2 from the package's own scheme, then `scripts/test-watch.sh 27 --without-building` runs the UI tests from the handed-over products, on the image's newest watchOS 27 simulator. It does not run the StoreKit tests ([#253](https://github.com/Geoffe-Ga/chrono-tarot/issues/253)). The leg was one job until it outgrew its 25-minute timeout ([ADR-0023](adr/0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md)).
- **Build for testing (watchOS 26)** (`xcode-27`, Xcode 27.2 pinned): `scripts/watch-sim.sh build-for-testing` builds the app and the watch scheme's tests with the watchOS 27 SDK, fails if the `.xctestrun` file leaves any of them out, and the job hands the build products, packed in a tar, to the next job.
- **Test (watchOS 26)** (`macos-26`, Xcode 26.6 pinned): `scripts/test-watch.sh 26 --package-tests` builds the package's test targets with Xcode 26.6 and the watchOS 26 SDK, from the package's own scheme, checks the `.xctestrun` file names every one, and runs them. `scripts/test-watch.sh 26 --store-tests` does the same for the StoreKit tests. Then `scripts/test-watch.sh 26 --without-building` runs the UI test from the handed-over products. All run on the image's preinstalled watchOS 26 simulator. Xcode 26.6 cannot load Swift Testing bundles that Xcode 27.2 built, which is why the unit tests are built here ([ADR-0013](adr/0013-test-watchos-26-on-the-macos-26-image.md), [ADR-0017](adr/0017-build-the-watchos-26-unit-tests-with-xcode-26.md)). The package-test and StoreKit-test steps fail unless the selected Xcode is Xcode 26.

The watchOS 26 and 27 legs are separate jobs, so one leg's failure never hides the other's result. Both run the package's unit tests on the simulator, not only on the Mac host (#73). In CI both legs run them through the package's own scheme, built with the leg's Xcode: Xcode 27.2 on watchOS 27 (ADR-0023) and Xcode 26.6 on watchOS 26 (ADR-0017). On a Mac, `scripts/test-watch.sh` with no option runs them through the watch scheme, whose test action lists every ChronoTarotKit test target beside the UI tests; `scripts/xcodeproj/check.py` fails if a directory under `Packages/ChronoTarotKit/Tests` is missing from it. Package code must therefore compile with Xcode 26.6 as well as Xcode 27.2: guard a watchOS 27-only API with `#available`, and newer-compiler syntax with `#if compiler(>=6.4)`. A failed or timed-out watch job keeps its result bundle as an artifact. Listed is not run: after a test run passes, `scripts/watch-sim.sh` reads its result bundle with `xcrun xcresulttool` and fails if any test target the run covers ran no test, because a target whose tests were all removed or disabled is still named in the `.xctestrun` file (#102).

### Coverage counts are exact under parallel tests

`scripts/test-package.sh` builds the coverage run with `-Xswiftc -Xllvm -Xswiftc -instrprof-atomic-counter-update-all`, on Linux and on macOS, so every profile counter update is an atomic add (#202). Swift Testing runs tests on parallel threads, and LLVM's profile counters are plain load-add-store increments by default: two threads hitting one counter at once lose an update. llvm-cov derives many region counts by subtracting one counter from another, so a lost update can make a rarely taken branch read as never run, and a module at a 100% threshold passed or failed on the same code. The Domain tests job read TarotCore at 795/797 lines in one run and 797/797 in the next, on #198.

swiftc has no `-fprofile-update=atomic` of its own. The option above is LLVM's instrumentation-pass switch (`InstrProfiling.cpp`), which emits the same atomic adds that clang's flag asks for. Measured on a Mac with TarotCore's tests, 15 runs each and `SWIFT_DETERMINISTIC_HASHING=1` (hash seeding otherwise varies how often `Hashable` code runs, and is not a coverage defect): without the option, the sum of TarotCore's region counts differed on every run, by up to 8,448, and three runs went negative and wrapped to about 2^63 when a subtraction met a lost increment; with it, all 15 runs gave the same sum. So a suite need not run serially for its coverage to be exact; `.serialized` is for tests that share state. A self-test case in `scripts/ci/scripts_selftest.py` fails if the coverage run loses the option.

### The simulator runtimes

`scripts/test-watch.sh` uses the pinned runtime for watchOS 26 and the newest installed one for watchOS 27, on an "Apple Watch Series 11 (46mm)" for watchOS 26 and an "Apple Watch Series 12 (46mm)" for watchOS 27. It addresses that simulator by its unique device id, never by its name, so a same-named simulator left on another runtime is never booted or tested on (#89). If simctl lists a simulator of that name on that runtime without exactly one UUID-valued field to take as its id, it stops instead of creating a second of the same name (#102). It fails if the boot has not finished within `WATCH_SIM_BOOT_TIMEOUT_S` seconds (default 600). A missing runtime or device type fails with the command that installs it; it never skips.

- **watchOS 27** ships with Xcode 27.
- **watchOS 26** is pinned to 26.2 (23S303) in `scripts/tools/versions.env`. CI's `macos-26` image has it preinstalled, beside 26.4 and 26.5; `scripts/test-watch.sh 26` uses the pinned build only, and fails if it is missing rather than fall back to another 26.x. Nothing is downloaded in CI: a runtime downloaded onto the `xcode-27` image was ejected mid-test (#88), so the leg moved ([ADR-0013](adr/0013-test-watchos-26-on-the-macos-26-image.md), superseding [ADR-0011](adr/0011-download-the-watchos-26-runtime-in-ci.md)). On a Mac, install one in Xcode's Settings > Components, or with `xcodebuild -downloadPlatform watchOS -buildVersion 26.2`.

### Running fewer watchOS legs locally

`CHECK_ALL_WATCH_OS` chooses which watchOS legs `scripts/check-all.sh` runs on a Mac. The default is `"26 27"`, the same as CI. It accepts only `26` and `27`; anything else, or an empty value, stops the gate before it runs anything. A leg you leave out is printed as `NOT RUN` just before the verdict, and the verdict names it. A leg you ask for whose runtime is missing fails the gate.

A Mac without Xcode 27 cannot run the watchOS 27 leg (Xcode 27 needs macOS Tahoe 26.6 or later). On such a Mac, run `CHECK_ALL_WATCH_OS=26 scripts/check-all.sh`, and leave the watchOS 27 leg to CI. The pre-push hook passes the variable through from your environment.

### Running gates in parallel

Gates may run at once from checkouts at different paths on one Mac, such as git worktrees or separate clones, because each checkout tests on simulators named for its own path. Two runs that shared one simulator killed each other's UI tests: one run's install, launch or teardown ended the other's test with "signal kill" (#110). `scripts/watch-sim.sh` names the simulator:

- `WATCH_SIM_DEVICE_NAME`, when it is set: the exact name, used for both legs, each on its own runtime. It must start with `ChronoTarot Watch` and a space, and must not be a name the script gave before #114 (below), or the script stops before it touches any simulator, so `clean` can never delete one you named by hand, nor one an older checkout may still use (#140);
- otherwise, in every checkout, the main one and CI's included: `ChronoTarot Watch <os> (<directory> <hash>)`, for example `ChronoTarot Watch 26 (lane-a 3f9c01b2)`. `<hash>` is the first 8 hex digits of the SHA-256 of the checkout's canonical path, and `<directory>` that path's last part, so two worktrees called `lane` in different folders, or two clones, never share a simulator, and one checkout keeps the same name from run to run (#114). The canonical path is the one the filesystem stores, which macOS reports for an open directory (`F_GETPATH`): `pwd -P` keeps whatever letter case it was given, which macOS ignores, and the `/System/Volumes/Data` firmlink spelling, so the same checkout reached through another spelling would get a second simulator (#140).

So `git worktree add ../lane-a` and `cd ../lane-a && scripts/bootstrap.sh && CHECK_ALL_WATCH_OS=26 scripts/check-all.sh` runs a gate that never touches the main checkout's simulator, nor another worktree's. Two runs in the same checkout still share its simulator and its build products under `.build/`; run one gate per checkout at a time, or give the second run its own `WATCH_SIM_DEVICE_NAME` and `WATCH_SIM_DERIVED_DATA`. Each run holds several gigabytes of memory, so check available memory before starting another.

Before removing a worktree, run `scripts/watch-sim.sh clean` in it. It deletes the build products and this checkout's simulators, the watchOS 26 and the watchOS 27 one, on watchOS runtimes only, shutting a booted one down first; it leaves every other simulator alone, and never touches a simulator of another platform, whatever its name. For a worktree already removed, find its simulators with `xcrun simctl list devices | grep "ChronoTarot Watch"` and delete each with `xcrun simctl delete <device id>`.

Simulators made before #114 have no hash in their names: `ChronoTarot Watch 26`, `ChronoTarot Watch 27`, and `ChronoTarot Watch <os> (<worktree directory>)`. No checkout's `clean` deletes them now, because a checkout still running an older copy of the script may be using one. `clean` lists each of them, as `Not deleted: … named as before #114`, with the `xcrun simctl delete <device id>` command that removes it. Once no checkout on the Mac runs the older script, delete them with those commands.

The simulator steps make the pre-push hook slower and heavier: on a Mac a push now builds the app and boots a simulator for each leg, minutes rather than seconds, and several gigabytes of memory while it runs. `scripts/watch-sim.sh` checks free disk and available memory before it builds and stops with a message when either is short.

## Changing a rule

1. Edit the config and say why in the pull request.
2. If it is a Swift project rule, add or update a fixture line in `scripts/lint/fixtures/` tagged `// expect: rule_name`.
3. Run `scripts/check-all.sh`.

To upgrade a tool, change its version and checksums in `scripts/tools/versions.env` (or run `pre-commit autoupdate --freeze` for hooks) and fix what the new version finds in the same pull request.
