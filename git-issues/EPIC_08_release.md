# epic: Release

## Epic Summary

Get ChronoTarot approved: privacy manifest, accessibility audit and pass, performance budgets measured on the slowest watch, About and attributions, mutation testing, the listing and review notes that argue guideline 4.3(b), and TestFlight.

## Scope

**In scope:**

- Privacy manifest, accessibility audit in CI, the A11Y-1 to A11Y-4 pass
- Performance checks for NFR-1 to NFR-3
- About screen, String Catalog audit, mutation testing on `TarotCore`
- Listing, review notes, TestFlight, the Airplane Mode release check (S3)

**Out of scope:**

- New features. This epic tightens and ships what exists

## Success Criteria

The epic is done when:

- [ ] The privacy label is Data Not Collected and the manifest says so
- [ ] Every screen passes the accessibility audit or its manual checklist
- [ ] A TestFlight build passes the Airplane Mode check and is submitted with the Marseille IAP
- [ ] App Review approves the app (S8)
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #57 tracer-skeleton: build(release): add the privacy manifest and run an accessibility audit in UI tests
- [ ] #58 polish: fix(a11y): label every control, reflow at the largest text size, and meet contrast
- [ ] #59 polish: perf: measure launch, draw, and frame rate against the budgets on the slowest watch
- [ ] #60 polish: feat(about): add About with attributions from provenance and audit the String Catalog
- [ ] #61 polish: test(core): run mutation testing on TarotCore and kill at least 80% of mutants
- [ ] #62 polish: docs(release): write the App Store listing and review notes that argue guideline 4.3(b)
- [ ] #63 polish: build(release): ship a TestFlight build, pass the Airplane Mode check, and submit

## Sequencing Notes

Issue 1 can start after Epic 1. The rest follow Epics 2–7.

## SPEC Reference

`docs/SPEC.md`: §6.5 Accessibility; §12.5 NFRs; §13 App Store readiness; §14 Risks
