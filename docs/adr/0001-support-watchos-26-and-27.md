# ADR-0001: Support watchOS 26 and 27

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d1-min-os`) |

## Context

ChronoTarot is built with the watchOS 27 SDK. The question was the oldest watch software that can install it.

Every Liquid Glass API the spec uses arrived in watchOS 26.0, so the interface looks the same on both versions. One API in the design is new in watchOS 27: `GeometryProxy.concentricCornerRadii`. One behaviour differs: a paged `TabView` reports a new selection at the start of a swipe on watchOS 26 and at the halfway point on watchOS 27.

## Decision

The deployment target is watchOS 26.0. Every change is tested on watchOS 26 and on watchOS 27.

## Options considered

- **watchOS 27 only.** One code path and one simulator runtime. It was the recommendation, because there are no existing users to strand and the target is easier to lower later than to raise. It was not chosen because it leaves out everyone who has not updated or cannot.
- **watchOS 26 and 27 (chosen).** A larger audience at launch, for a small amount of version-specific code and a doubled test run.

## Consequences

- Code that uses a watchOS 27 API sits behind an availability check and has a watchOS 26 fallback. Card corners use a DesignSystem token on watchOS 26.
- Nothing may depend on when a `TabView` selection changes during a swipe.
- CI runs the watch tests on both runtimes. GitHub's `xcode-27` image ships watchOS 27 simulators only, so the first epic has to settle how the watchOS 26 runtime reaches the runner.
- SwiftLint's `deployment_target` rule is set to 26.0, so an availability check for watchOS 26 or earlier is flagged as redundant.
- Raising the minimum later would strand wearers. Treat watchOS 26 support as lasting at least until watchOS 28 ships.
