# ADR-0041: Split the strict build by platform, and `swiftlint analyze` by rule

| | |
| --- | --- |
| **Status** | Accepted; the owner has not ruled on it and may reverse it |
| **Date** | 2026-12-28 |
| **Decided by** | The implementer of [#262](https://github.com/Geoffe-Ga/chrono-tarot/issues/262), recorded for the owner |
| **Amends** | [ADR-0023](0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md), whose "Strict build (watchOS 27)" job becomes two |

## Context

ADR-0023 gave the strict build a job of its own, with the project check and the package's tests on the Mac host. It took 8.5 to 14 minutes then. As the code grew it reached 28, and run 52248144042 was cancelled at its 30-minute cap with every check passed. The cap went to 60 as a stopgap (#263).

Minutes per part, from the logs of the 14 green runs from 52199601823 to 52328857059, and of the last two on `main`:

| Part | 14 runs | 52312155943 | 52328857059 |
| --- | --- | --- | --- |
| Host tests and coverage | 2.2 to 4.6 | 4.1 | 4.6 |
| Build the watch scheme | 2.5 to 5.2 | 4.3 | 5.0 |
| Build the StoreKit tests | 0.1 to 0.5 | 0.3 | 0.3 |
| Build the package for macOS | 1.4 to 2.8 | 1.9 | 2.7 |
| Check warnings and flags | under 0.1 | under 0.1 | under 0.1 |
| `swiftlint analyze` | 8.9 to 16.6 | 16.6 | 15.2 |
| The whole job | 15.4 to 28.4 | 27.5 | 28.1 |

Analyze is over half of the job, so neither split ADR-0023 names is enough. A job with analyze alone would take up to 17 minutes and grow with the code. A job with the watch builds and analyze would take up to 22.

Two facts about analyze, measured with SwiftLint 0.65.1 on a 10-core Mac with Xcode 26.3, 661 files:

- **It uses one core, and its time is the sum of its rules'.** All four rules took 351 s. Alone, `unused_import` took 206 s, `unused_declaration` 156 s, `capture_variable` 9 s and `typesafe_array_init` 1 s. In two processes side by side, `unused_import` in one and the rest in the other, they took 220 s, 0.63 of the time. The two held 1.8 and 1.5 GB of memory at most.
- **It takes nothing from the package's macOS build.** SwiftLint uses the first compiler command that names a file, and the watch build comes first in the log and compiles every file but the StoreKit tests, which their own build does. A function planted with its only use inside `#if os(macOS)` was reported as unused with the macOS log and without it. So leaving that log out changes no result.

## Decision

**`scripts/strict-build.sh` has two parts, and each has a CI job.** With no argument, as `scripts/check-all.sh` calls it, it runs both.

- **Strict build (watchOS 27)** runs `scripts/generate-project.sh --check` and `scripts/strict-build.sh --part watch`: the watch scheme's and the StoreKit tests' builds, their warnings and flags, and all of analyze.
- **Package tests and strict build (macOS)** runs `scripts/test-package.sh`, the coverage gate's only source, and `scripts/strict-build.sh --part package`: the package's macOS build, its warnings and flags.

**Analyze runs as two processes side by side, split by rule and never by file.** `unused_declaration` looks for uses in the files it is given, so each process reads all of them. Both are waited for, and each must exit 0 with a summary that counts every Swift file.

These hold the split in place:

- `scripts/ci/scripts_selftest.py` reads the script's list of parts and fails unless each is run by exactly one unconditional step in `ci.yml`, and the gate runs the script with no argument.
- `scripts/ci/tests/test_strict_build_parts.py` fails unless the two analyses together run every rule under `analyzer_rules` in `.swiftlint.yml`.
- Each part requires every module of the package in its own log. Before, a module in either build's log satisfied the check for both. The flags check also fails on a compile error in the log, because analyze's check no longer reads the package's.

## Expected times

These are sums of the parts above, with analyze at 0.63. They are not yet measured on CI.

| Job | Expected | Timeout |
| --- | --- | --- |
| Strict build (watchOS 27) | 9 to 16 min | 35 |
| Package tests and strict build (macOS) | 4 to 8 min | 15 |

The runner has 3 cores and 7 GB of memory, less than the Mac, so the 0.63 is the figure to check on the first runs.

## Options considered

- **Two jobs by platform, with analyze in two processes (chosen).** One more job, no hand-off between jobs, and the gate on a Mac gets faster too.
- **Hand the compiler log to an analyze job.** Analyze needs the build's DerivedData, 2.2 GB here, at the same absolute paths, because the log names file lists and modules in it. Without them SwiftLint analyzes 0 files and exits 0. The job would still take up to 17 minutes, after waiting for the build.
- **The two halves of analyze in two jobs, each with its own watch build.** Free of any contention, but two more jobs, and the watch build runs twice. This is the next split if the first job nears 20 minutes: `unused_import` is the larger half.
- **Only move the host tests out.** That leaves up to 24 minutes.
- **Split analyze by module.** `unused_declaration` would report every declaration another module uses.

## Consequences

- CI has nine jobs instead of eight. With the Claude review a pull request has ten checks, not nine, and anything that counts them must change.
- A run uses about a minute more of runner time for the extra job's set-up.
- The gate on a Mac holds two SwiftLint processes, about 3.3 GB at their peaks, where it held one of 1.7 GB.
- Code inside `#if os(macOS)` is still compiled and held to the flags, but not analyzed, as before.
