# ADR-0017: Build the watchOS 26 unit tests with Xcode 26 on `macos-26`

| | |
| --- | --- |
| **Status** | Accepted; amended by [ADR-0023](0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md), which builds the watchOS 27 package tests the same way, with Xcode 27.2. The owner may reverse it |
| **Date** | 2026-12-03 |
| **Decided by** | The owner, on 2026-12-03 ([#73, rulings comment](https://github.com/Geoffe-Ga/chrono-tarot/issues/73#issuecomment-7393588042)); the details are the implementer's |
| **Amends** | [ADR-0013](0013-test-watchos-26-on-the-macos-26-image.md) |

## Context

ADR-0001 requires every change to be tested on watchOS 26 and watchOS 27. Until #73, the package's unit tests (every ChronoTarotKit test target) ran only with `swift test` on the Mac host, so they never ran on either simulator. #73 adds them to the watch scheme's test action.

That works on the watchOS 27 leg, which builds and tests with Xcode 27.2 on `xcode-27`. It does not work on the watchOS 26 leg as ADR-0013 split it, where Xcode 27.2 builds the test products and Xcode 26.6 runs them on `macos-26`. In run 47188078760 the UI test passed there, but none of the package's test bundles loaded:

```text
dlopen(.../Debug-watchsimulator/AppShellTests.xctest/AppShellTests): Symbol not found:
  _$s7Testing14__SourceBoundsV21__uncheckedLowerBound05upperF0AcA0B8LocationV_Si4line_Si6columnttcfC
  Expected in: /Applications/Xcode_26.6.app/.../WatchSimulator.platform/Developer/Library/Frameworks/Testing.framework
```

The cause is the macros. Swift 6.4 (Xcode 27.2) expands `@Test` and `#expect` into calls to `Testing.__SourceBounds`, which is new in Xcode 27's Swift Testing. At run time Xcode 26.6 injects its own `Testing.framework`, which lacks the symbol. ADR-0013's consequences foresaw this kind of failure for XCTest APIs. For Swift Testing it is not a matter of which APIs the tests call: every test bundle Xcode 27 builds needs the newer framework.

## Decision

On the watchOS 26 leg, the "Test (watchOS 26)" job on `macos-26` builds the package's unit tests itself, with its pinned Xcode 26.6 and the watchOS 26 SDK, and runs them on the pinned watchOS 26.2 (23S303) simulator: `scripts/test-watch.sh 26 --package-tests`, which runs `scripts/watch-sim.sh --os 26 package-tests`.

- It builds the package's own `ChronoTarotKit` scheme, from `Packages/ChronoTarotKit`, with `xcodebuild build-for-testing` for any watchOS simulator, into `.build/PackageDerivedData`. Then it runs `xcodebuild test-without-building` on the simulator, addressed by its device id, after its boot.
- It fails if the selected Xcode's major version is not 26. That way the watchOS 26 unit tests cannot quietly be built with Xcode 27. It also fails if the `.xctestrun` file leaves out any directory under `Packages/ChronoTarotKit/Tests`.
- The app and the UI test keep ADR-0013's split. Xcode 27.2 builds them on `xcode-27`, and Xcode 26.6 runs them on `macos-26`. `scripts/watch-sim.sh test-without-building` checks that the `.xctestrun` file names the UI test and runs it alone (`-only-testing:ChronoTarotUITests`), so Xcode 26.6 never tries to load the package bundles Xcode 27.2 built.
- The job sets `DEVELOPER_DIR` once, for every step, and no step overrides it. `scripts/ci/scripts_selftest.py` checks both.
- The watchOS 27 leg is unchanged. `xcodebuild test` of the watch scheme runs the UI test and every package test target with Xcode 27.2. The host `swift test` with coverage also stays on that job. It is the coverage gate's only source.

A failing test fails each leg. On watchOS 27 the one `xcodebuild test` fails. On watchOS 26 either step fails: the package-test step or the UI-test step.

## Options considered

- **Build the package tests with Xcode 26.6 on `macos-26` (chosen by the owner).** The unit tests run on the watchOS 26 runtime, and CI now shows that the package compiles with both toolchains. The cost is that package code which uses watchOS 27-only APIs needs `#if compiler(>=6.4)` or `#available` guards to compile with the watchOS 26 SDK. Today none does, and no guard was needed. The unit tests on watchOS 26 also exercise a build of the package code from a different compiler than the one that ships it. The watchOS 26 UI test still runs the shipped build.
- **Ship Xcode 27.2's `Testing.framework` with the test products** and make the `macos-26` runner load it. This is unproven: the framework may require watchOS 27 at run time, and it is the kind of runtime surgery ADR-0013 avoided.
- **Keep the package tests off the watchOS 26 leg**, and run them on the watchOS 27 simulator and the Mac host only. This is against ADR-0001 and #73.
- **Build and test everything on `macos-26` with Xcode 26.6.** That is ADR-0013's fallback. It would also move the app and the UI test off the watchOS 27 SDK that the app ships with.

## Consequences

- "Test (watchOS 26)" does more: it builds the package and its tests, then runs them and the UI test. Its timeout goes from 25 to 35 minutes.
- Package code has to compile with Xcode 26.6's Swift as well as Xcode 27.2's. A watchOS 27-only API needs `#available(watchOS 27, *)` at the call, and anything that needs the newer compiler needs `#if compiler(>=6.4)`. The "Test (watchOS 26)" job fails if either guard is missing.
- `.build/PackageDerivedData` holds the package-test build. `scripts/watch-sim.sh clean` removes it. A failed, timed-out or cancelled run keeps its result bundle beside the UI test's.
- Run locally with one Xcode, `scripts/test-watch.sh 26` still builds the watch scheme and runs all its tests, the UI test and every package target, with that Xcode. The split is only for CI's two images.
- If Xcode 27's Swift Testing stops needing symbols Xcode 26 lacks, or the `xcode-27` image can run a watchOS 26 simulator again (actions/runner-images#14946), this decision can be revisited.
