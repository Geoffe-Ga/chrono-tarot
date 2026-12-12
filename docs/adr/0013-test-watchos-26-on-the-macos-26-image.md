# ADR-0013: Build the watchOS 26 leg on `xcode-27` and test it on `macos-26`

| | |
| --- | --- |
| **Status** | Accepted, amended by [ADR-0017](0017-build-the-watchos-26-unit-tests-with-xcode-26.md): the package's unit tests for watchOS 26 are built with Xcode 26.6 on `macos-26`; the app and the UI test keep this split. Amended by [ADR-0023](0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md): the watchOS 27 leg is split the same way. The owner may reverse it |
| **Date** | 2026-12-03 |
| **Decided by** | The owner, who chose the `macos-26` image on 2026-12-03 ([#88, decision comment](https://github.com/Geoffe-Ga/chrono-tarot/issues/88#issuecomment-7386524963)); the spike and the details are the implementer's |
| **Supersedes** | [ADR-0011](0011-download-the-watchos-26-runtime-in-ci.md) |

## Context

ADR-0001 requires every change to be tested on watchOS 26 and watchOS 27, built with the watchOS 27 SDK. ADR-0011 ran both legs on GitHub's `xcode-27` image and downloaded the watchOS 26.2 runtime onto it, because that image has watchOS 27 simulators only.

That leg failed without a code change (#88, run 47043496374). The `xcode-27` image registers watchOS 27.0 (24R362) twice, and about every ten minutes `simdiskimaged` tries to clean up the duplicate. In that run the clean-up ejected the downloaded watchOS 26.2 runtime (23S303) while the UI test was running on it, and the simulator shut down underneath the test. This is actions/runner-images#14946. Whether a run fails depends on whether the UI test overlaps that ten-minute window, so the leg was flaky. CI has no retries (QE-11), and a flaky check is worse than none (CLAUDE.md, non-negotiable 6).

The `macos-26` image has watchOS 26 simulators preinstalled and Xcode up to 26.6, but no Xcode 27 and no watchOS 27 SDK. Nothing is downloaded onto it, so the duplicate-runtime clean-up has nothing of ours to eject.

## Decision

The watchOS 26 leg is two jobs:

- **Build for testing (watchOS 26)** runs on `xcode-27` with Xcode 27.2 pinned through `DEVELOPER_DIR`, the same toolchain and SDK as the watchOS 27 leg. `scripts/watch-sim.sh build-for-testing` builds the app, its UI tests and the `.xctestrun` file for `generic/platform=watchOS Simulator`. The job packs the build products in a tar, which keeps the executable bits an artifact's zip would drop, and uploads it with a SHA-pinned `actions/upload-artifact`, kept for one day.
- **Test (watchOS 26)** runs on `macos-26` with Xcode 26.6 pinned through `DEVELOPER_DIR`. It downloads and unpacks the tar and runs `scripts/test-watch.sh 26 --without-building`, which boots an "Apple Watch Series 11 (46mm)" on watchOS 26.2 (23S303) and runs `xcodebuild test-without-building` against the one `.xctestrun` file.

The watchOS 26 runtime stays pinned to 26.2 (23S303), the build ADR-0011 chose, through `WATCHOS_26_RUNTIME_VERSION` and `WATCHOS_26_RUNTIME_BUILD` in `scripts/tools/versions.env`. The `macos-26` image ships it preinstalled beside 26.4 and 26.5. `scripts/watch-sim.sh` uses that build and no other: if it is not installed, the leg fails with the command that installs it, and never falls back to another 26.x runtime. A new image that adds a newer 26.x therefore cannot change what is tested; one that drops 26.2 fails loudly.

`scripts/install-watch-runtime.sh` is removed. No job downloads or imports a simulator runtime; `scripts/ci/scripts_selftest.py` fails if one does.

The watchOS 27 leg is unchanged: one job on `xcode-27` that builds and tests.

## Options considered

- **Build with the watchOS 27 SDK on `xcode-27`, test on `macos-26` (chosen).** It keeps ADR-0001's single SDK, and nothing on the test runner is downloaded. ADR-0011 listed it as unproven, since Xcode 26.6 has to run products Xcode 27.2 built. The spike proved it: run 47141772258, a workflow_dispatch on this branch at b489b05, passed "Test (watchOS 26)" on `macos-26`: Xcode 26.6 ran `ChronoTarot Watch App_watchsimulator27.2-arm64-x86_64.xctestrun` on a watchOS 26.5 simulator, executed the one UI test with no failures, and printed `TEST EXECUTE SUCCEEDED`. The build job took 1 min 32 s and the test job 3 min 38 s, against 9 min for the watchOS 27 leg, so the split does not lengthen a run. Locally, a deliberate break in `SmokeUITests.swift` made the same split exit 65 with `TEST EXECUTE FAILED`, and it passed again after the revert, so the split reports a failing test as a failure. The cost is a second runner, an artifact hand-off, and a leg whose build and test use different Xcodes.
- **Build and test on `macos-26` with Xcode 26.6 and the watchOS 26 SDK.** One job, one Xcode, but against ADR-0001: code that calls a watchOS 27 API behind `#available` would not compile with the 26 SDK without `#if compiler` or SDK guards around every such call. Kept as the fallback if the split stops working.
- **Stop `simdiskimaged` on `xcode-27` once the runtime is mounted.** A job with it stopped passed in runner-images#14946. It needs `sudo launchctl` on a hosted runner, which is surgery on the image that a new image can break without notice.
- **Install the runtime with `xcodebuild -importPlatform` from an exported bundle.** runner-images#14946 reports imported runtimes register once, under `Cryptex/Images`. That fixes our runtime's registration but not the image's duplicate watchOS 27.0 entry, which is what triggers the clean-up, and it adds a cached multi-gigabyte bundle that the workflow audit treats as a poisoning surface.
- **Wait for GitHub's image fix.** A contributor to runner-images#14946 says one is expected shortly. Until it lands every pull request would carry a flaky required leg, or none.
- **A self-hosted Mac.** Full control of runtimes, but a machine to own, patch and secure, and a runner that runs code from pull requests.

## Consequences

- The tested runtime is 26.2 (23S303) in CI and on the development Mac alike. Left unpinned, `macos-26` would have run its newest 26.x, 26.5, and moved with every image update; the spike run 47141772258 did run on 26.5, before the pin. `scripts/test-watch.sh` prints the Xcode and the runtimes first, so each log shows which one a result belongs to. Moving to a newer 26.x means changing the two lines in `scripts/tools/versions.env`.
- The check names changed. "Build and test (watchOS 26)" is gone; "Build for testing (watchOS 26)" and "Test (watchOS 26)" replace it, and "Build and test (watchOS 27)" is unchanged. No check name is required by branch protection today, so nothing has to be renamed there; if one is made required later, it must be the new names.
- Xcode 26.6 running Xcode 27.2's test products is not something Apple documents. The UI tests compile against Xcode 27.2's XCTest, but at run time they load Xcode 26.6's XCTest and XCUIAutomation from the `macos-26` image. A test that called an XCTest or XCUIAutomation API new in Xcode 27 would therefore fail loudly at launch with a missing symbol, not pass quietly; keep the UI tests to APIs Xcode 26 has. If a later Xcode 27 produces products Xcode 26 cannot run, the leg fails loudly, and the fallback is to build and test on `macos-26` with the 26 SDK, with the `#available` cost above, chosen by the owner in a new ADR.
- When runner-images#14946 is fixed, this decision can be revisited; going back to one image would mean restoring a runtime download.
- The leg needs two runners, and the test job waits for the build. The hand-off artifact is kept for one day.
