# epic: Walking skeleton

## Epic Summary

Stand up the project, the `ChronoTarotKit` package, the empty iOS container, strict compiler settings, and the macOS and Linux CI jobs, then thread one end-to-end draw through a three-card stub deck into an in-memory journal. After this epic every area is reachable with stub data and CI builds and tests on watchOS 26 and 27.

## Scope

**In scope:**

- Xcode project: watch app target, iOS container target (no sources), UI test target
- `Packages/ChronoTarotKit` with every module from §9.2 present as a compiling stub
- Strict compiler settings in `.xcconfig` and `Package.swift` (QE-1 to QE-4)
- CI jobs: Linux domain tests, macOS build-and-test on watchOS 26 and 27, archive guard (§12.4)
- Composition root in `AppShell` with `Live/` implementations of clock, calendar, and random source (ARCH-5, ARCH-6)
- A tracer draw: stub deck, stub draw, in-memory journal, one XCUITest

**Out of scope:**

- Real deck content and the manifest format (Epic 2)
- The real draw engine and reveal (Epic 3)
- SwiftData persistence (Epic 5)
- Widget extension target (Epic 7)

## Success Criteria

The epic is done when:

- [ ] A clean clone builds and launches to the Draw area on watchOS 26 and 27 simulators
- [ ] Tapping draw shows a stub card and the Journal area lists it
- [ ] `scripts/check-all.sh` runs build and tests in addition to static checks
- [ ] The macOS, Linux, and archive-guard CI jobs are green on `main`
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #13 tracer-skeleton: build(app): create the project, the ChronoTarotKit package, and the empty iOS container
- [ ] #14 tracer-skeleton: ci: add Linux domain tests and macOS build-and-test on watchOS 26 and 27
- [ ] #15 core: build: turn on the strict compiler settings and enforce per-module coverage
- [ ] #16 core: feat(app): thread a tracer draw from a stub deck into an in-memory journal
- [ ] #17 edges: ci: add the archive guard for the container, the embedded watch app, and the size budget

## Sequencing Notes

Blocks every other epic. Epic 8's skeleton may start once issue 2 (CI) lands.

## SPEC Reference

`docs/SPEC.md`: §5 Platform and constraints; §9 Architecture; §12 Quality engineering; §13.5 Distribution; §16 row 1
