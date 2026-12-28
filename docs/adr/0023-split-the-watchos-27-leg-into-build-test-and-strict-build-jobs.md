# ADR-0023: Split the watchOS 27 leg into build, test and strict-build jobs

| | |
| --- | --- |
| **Status** | Accepted; amended by [ADR-0041](0041-split-the-strict-build-by-platform-and-analyze-by-rule.md), which splits the strict build's job in two. The owner may reverse it |
| **Date** | 2026-12-12 |
| **Decided by** | The implementer, on the owner's standing instruction to make the watchOS 27 leg fit its budget without weakening any check |
| **Amends** | [ADR-0013](0013-test-watchos-26-on-the-macos-26-image.md) and [ADR-0017](0017-build-the-watchos-26-unit-tests-with-xcode-26.md), which left the watchOS 27 leg as one job |

## Context

Until this change the watchOS 27 leg was one job, "Build and test (watchOS 27)", on `xcode-27` with a 25-minute timeout. It ran the project check, the host package tests with coverage, the strict build with `swiftlint analyze`, and `scripts/test-watch.sh 27`, which built the watch scheme and ran its UI tests and every package test target.

When the timeout was set, the job took 6 minutes (run 46926752436). As the app grew it took 15 to 23 minutes on the 14 green runs from 48962588443 to 49008767434. On those runs the host tests took 1.3 to 2.5 minutes, the strict build 6.7 to 11.0, and the watch build and tests 5.4 to 10.6. On pull request #176, run 49012740314 reached the cap at 25 min 14 s. Its strict build took 11.4 minutes, and every test that had run had passed, when the job ended with "The operation was canceled". Every pull request was one slow runner away from a false red.

The watchOS 26 leg was already split, by ADR-0013, into "Build for testing (watchOS 26)" and "Test (watchOS 26)". On the same runs those took 1.9 to 4.2 and 7.8 to 11.6 minutes.

## Decision

The watchOS 27 leg runs in three jobs, all on `xcode-27` with Xcode 27.2 pinned through `DEVELOPER_DIR`:

- **Strict build (watchOS 27)** runs `scripts/generate-project.sh --check`, `scripts/test-package.sh` (the host tests with coverage, the coverage gate's only source) and `scripts/strict-build.sh`. Timeout 30 minutes: on the runs above it would have taken 8.5 to 14 minutes.
- **Build for testing (watchOS 27)** runs `scripts/watch-sim.sh build-for-testing`, packs the build products in a tar and uploads them for one day. It is the same build as "Build for testing (watchOS 26)". Timeout 15 minutes, over three times that job's slowest 4.2.
- **Test (watchOS 27)** needs the build job. It unpacks the products and runs `scripts/test-watch.sh 27 --package-tests`, then `scripts/test-watch.sh 27 --without-building`, on the newest watchOS 27 simulator, as "Test (watchOS 26)" does on watchOS 26. A failed, timed-out or cancelled run keeps both result bundles. Timeout 35 minutes, as "Test (watchOS 26)" has.

Every check the one job ran still runs, and each still fails the run:

- `--package-tests` checks that the selected Xcode is Xcode 27, that the `.xctestrun` file names every directory under `Packages/ChronoTarotKit/Tests`, and that each of those targets runs at least one test.
- `--without-building` runs the UI tests, less the Double Tap UI tests, which ran on watchOS 26 only before this change too (#30, #139). It checks that the UI test target runs at least one test.
- Nothing is retried or skipped, and the watchOS 27 run still uses Xcode 27.2.

`scripts/check-all.sh` on a Mac is unchanged. It still runs `scripts/test-watch.sh 27`, which builds and tests in one step with one Xcode.

## Options considered

- **Three jobs: build, test, and the strict build beside them (chosen).** Each job finishes in about half its timeout or less. The strict build runs in parallel with the build and test, so a run's wall-clock time drops from 15 to 23 minutes to about the longer of the two branches, roughly 9 to 15 minutes. The cost is a third `xcode-27` runner per run. The repository is public, so standard runners cost nothing, and the run uses no more runner minutes than before: the work is the same, apart from about a minute of set-up per extra job and the package-test build moving out of the one `xcodebuild test`.
- **Two jobs, with the strict build and host tests in the build job.** This fits the timeouts too, but the test job waits for the strict build. The build job would take 12 to 18 minutes and the test job up to 12 more, so a run would take longer than before.
- **Two jobs, with the strict build and host tests in the test job.** That job would run the strict build and every watch test in sequence, 15 to 24 minutes, which is the same overrun again.
- **Keep one job and raise its timeout.** Measured times climbed from 6 to 23 minutes as the app grew, and they will keep climbing, so every raise would buy time only until the next. A longer job also delays every verdict.
- **Have the watchOS 27 test job reuse the watchOS 26 build job's products.** Both jobs run the same build with the same Xcode, so this would save a runner. It ties the two legs' check names and artifacts together, and a failure in the shared build would show up as both legs failing. It is left for later if runner time starts to matter.

## Consequences

- The check names change. "Build and test (watchOS 27)" is gone; "Strict build (watchOS 27)", "Build for testing (watchOS 27)" and "Test (watchOS 27)" replace it. On 2026-12-12 `main` had no branch protection and no rulesets (`gh api repos/Geoffe-Ga/chrono-tarot/branches/main/protection` answered "Branch not protected"), so no required check had to change. If checks are made required later, they must be the new names.
- On CI the watchOS 27 package tests are built from the package's own `ChronoTarotKit` scheme, not the watch scheme's test action, as they are on watchOS 26. `scripts/xcodeproj/check.py` still requires the watch scheme to list every package test target, and `scripts/check-all.sh` still runs them through it on a Mac.
- `scripts/ci/scripts_selftest.py` checks the three jobs, the hand-off between the build and test jobs of each leg, each test job's single `DEVELOPER_DIR`, and that each keeps both result bundles. It also runs `scripts/test-watch.sh 27 --package-tests` and `27 --without-building` against its fake tools.
- If the strict build alone outgrows its timeout, the next split is between its two builds (the watch scheme and the package for macOS) or between the strict build and `swiftlint analyze`. Raising the timeout is the stopgap.
