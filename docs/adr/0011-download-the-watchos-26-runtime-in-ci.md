# ADR-0011: Download the watchOS 26 simulator runtime in CI

| | |
| --- | --- |
| **Status** | Superseded by [ADR-0013](0013-test-watchos-26-on-the-macos-26-image.md) |
| **Date** | 2026-12-02 |
| **Decided by** | The implementer of #14, recorded for the owner |

## Context

ADR-0001 requires every change to be tested on watchOS 26 and watchOS 27, and the app is built with the watchOS 27 SDK. GitHub's only image with Xcode 27 is `xcode-27` (actions/runner-images README; image 20261123.0387.2). It has Xcode 27.0, 27.1 (the default) and 27.2, and watchOS 27.0 and 27.2 simulators only. The `macos-26` image has watchOS 26.2, 26.4 and 26.5 simulators, but no Xcode 27 and no watchOS 27 SDK. ADR-0001 left this epic to settle how a watchOS 26 runtime reaches the runner.

CI has no retries (QE-11), and a flaky check is worse than none (CLAUDE.md non-negotiable 6). runner-images#15374, open since 2026-11-27, reports that iOS and tvOS 26.x runtimes downloaded on the `xcode-27` image often fail `xcodebuild test`.

## Decision

- Both legs run on `xcode-27` with Xcode pinned through `DEVELOPER_DIR=/Applications/Xcode_27.2.app`, so they build with the same SDK.
- The watchOS 26 leg first runs `scripts/install-watch-runtime.sh 26`. It downloads watchOS 26.2, build 23S303, arm64, with `xcodebuild -downloadPlatform`, and fails unless exactly that build is then installed. The version, build and architecture are pinned in `scripts/tools/versions.env`. 26.2 (23S303) is the runtime the development Mac already has, so a local run and the CI leg use the same build.
- `scripts/test-watch.sh 26|27` runs the tests on an "Apple Watch Series 12 (46mm)" for watchOS 27, as the runner image names it, and on an "Apple Watch Series 11 (46mm)" for watchOS 26, the model watch-sim.sh already used for watchOS 26.
- If the watchOS 26 leg fails for reasons in the runtime rather than the code, as runner-images#15374 describes, it is not retried. The failure is reported with its run links and this decision is revisited.

## Options considered

- **Download the runtime on `xcode-27` (chosen).** One image, one Xcode and one SDK for both legs, and every step is a script that runs the same way on a Mac. The cost is a multi-gigabyte download on every watchOS 26 run, and the stability risk in runner-images#15374.
- **Cache the runtime's disk image with `actions/cache` and use `xcodebuild -importPlatform`.** Saves the download. runner-images#14946 reports `simdiskimaged` remounting job disk images on `xcode-27`, and a cache adds a poisoning surface that the workflow audit flags. Worth trying if the download proves slow, not first.
- **Run the watchOS 26 leg on `macos-26`.** Its simulators are preinstalled, but it has only Xcode 26, so that leg would build with the watchOS 26 SDK, against ADR-0001.
- **Build on `xcode-27` and run `test-without-building` on `macos-26`.** Keeps the 27 SDK, but an older Xcode reading a newer Xcode's test products is unproven, and it splits one leg across two runners.
- **A self-hosted Mac.** Full control of runtimes, but a machine to own, patch and secure.

## Consequences

- The watchOS 26 leg is slower than the watchOS 27 leg by the download time, which each run's log prints.
- Moving to a newer watchOS 26 runtime means changing three lines in `scripts/tools/versions.env`.
- If runner-images#15374 makes the leg fail without a code change, the fallback is the cache-and-import option or a self-hosted runner, chosen by the owner in a new ADR.
