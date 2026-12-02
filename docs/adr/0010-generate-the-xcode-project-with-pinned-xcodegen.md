# ADR-0010: Generate the Xcode project with a pinned XcodeGen

| | |
| --- | --- |
| **Status** | Accepted; the owner may reverse it |
| **Date** | 2026-12-01 |
| **Decided by** | The implementer of #13, recorded for the owner |

## Context

Epic 1 creates `App/ChronoTarot.xcodeproj` with three targets: the watch app, the empty iOS container the App Store requires (REL-9), and a UI-test target. Its shared scheme never builds the container (REL-11).

A `project.pbxproj` is a large file of cross-referenced object IDs. Nobody reviews one by reading it, and Xcode rewrites parts of it when the project is opened in a newer version. The owner asked for Xcode work to be done by scripts saved in the repository, so that the same commands give the same result on any Mac.

The repository already pins every tool by version and SHA-256 in `scripts/tools/versions.env` and installs it with `scripts/tools/install.sh`. CI's gate runs on Linux.

## Decision

- `App/project.yml` is the source of truth for the project. `scripts/generate-project.sh` turns it into `App/ChronoTarot.xcodeproj` with XcodeGen 2.47.0, pinned by SHA-256 and installed into `.tools/`.
- The generated project is committed, so a clean clone opens it without installing anything. It is never edited by hand: change `project.yml` and regenerate.
- Sources use XcodeGen's `syncedFolder` (Xcode 16 synchronized folders, `projectFormat: xcode16_0`, `objectVersion` 77, which every Xcode from 16.0 on opens), so adding a Swift file does not change the project file.
- `scripts/generate-project.sh --check` regenerates and fails if the committed project differs. It runs in `scripts/check-all.sh`. XcodeGen ships for macOS only, so on Linux the step prints `SKIPPED` and says why; the macOS CI job in #14 enforces it there.
- `scripts/xcodeproj/check.py` reads the committed project with the Python standard library and checks the invariants the spec sets: three targets, the container's product type and empty sources, the embedded watch app, the deployment target, the bundle identifiers, and a scheme that never names the container. It runs on Linux and macOS, and `scripts/xcodeproj/check_selftest.py` proves it fails on broken copies of the project.

## Options considered

- **XcodeGen 2.47.0 (chosen).** Expresses everything the project needs: a `watchapp2-container` target, a single-target watchOS app embedded through an "Embed Watch Content" phase, a UI-test target, a local Swift package, synchronized folders, and a hand-written scheme. Released 2026-11-17, the most settled of the three recent releases.
- **XcodeGen 2.49.0.** The newest release (2026-11-25), with fixes for Xcode 27.2. Three releases in eight days is a reason to wait; move to it when the macOS CI job needs Xcode 27.2.
- **Tuist.** Swift manifests and a larger toolchain with its own cache and project model. More than three targets need.
- **A hand-written synchronized-folder project plus a checker.** No generator to pin, but nothing can reproduce the file: a broken object reference passes the checker and shows up only when Xcode opens the project, and each Xcode upgrade rewrites it into an unreviewable diff.
- **A Python renderer of our own.** Owning a pbxproj writer is more first-party code than the problem deserves.

## Consequences

- Change targets, settings and schemes in `App/project.yml`, then run `scripts/generate-project.sh`. A hand edit to the project file fails the `--check` step on the next run.
- Until #14 adds a macOS CI job, the regeneration check runs only on a Mac (locally and through the pre-push hook). `check.py` runs everywhere.
- Upgrading XcodeGen follows the same rule as SwiftLint and SwiftFormat: change the version and checksum, regenerate, and commit the resulting project diff in the same pull request.
- Build settings beyond what the targets need (warnings as errors, upcoming features, shared `.xcconfig` files, QE-1 to QE-4) arrive in #15, through `project.yml`.
