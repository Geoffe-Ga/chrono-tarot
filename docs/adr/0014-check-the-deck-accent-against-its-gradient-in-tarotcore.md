# ADR-0014: Check a deck's accent against its gradient, at 3:1, in TarotCore

| | |
| --- | --- |
| **Status** | Accepted; extended by [ADR-0040](0040-the-interface-colours-are-derived-from-the-decks-theme.md), which derives the colours that text lies on |
| **Date** | 2026-12-03 |
| **Decided by** | The owner, in the Epic 2 audit (rulings recorded on #6 and #19); the formula and the code are the implementer's of #19 |

## Context

The last rule of section 8.5 said that theme colours "meet contrast requirements against the text tokens". As written it could not be built or met:

- The text tokens are `Palette.primaryText` and `Palette.secondaryText`, which are SwiftUI's semantic `Color.primary` and `Color.secondary`. They have no fixed RGB value, so there is nothing to compute a ratio against.
- Deck validation lives in `TarotCore`, which imports Foundation only (ARCH-3) and so cannot see `DesignSystem`.
- The spec's own example theme failed every natural reading. Its gradient stop `#C9A227` is 2.42:1 against white, and its accent `#7B5CD6` is also its middle gradient stop, so the accent was 1:1 against the colour it sits on.

## Decision

- **The rule.** A deck's accent reaches a WCAG 2 contrast ratio of at least **3:1** against **each** stop of its gradient. 3:1 is the WCAG minimum for graphical objects and interface components (success criterion 1.4.11), which is what the accent colours. Text tokens are not involved.
- **The math.** WCAG 2 relative luminance: each 8-bit sRGB channel `c = v / 255` is linearised as `c / 12.92` when `c <= 0.04045`, else `((c + 0.055) / 1.055) ^ 2.4`; luminance is `0.2126 R + 0.7152 G + 0.0722 B`; the ratio is `(lighter + 0.05) / (darker + 0.05)`.
- **Where it lives.** The threshold (`Contrast.minimumAccentRatio`) and the math (`Contrast.ratio`) are fixed in `TarotCore`, and run when a deck pack is validated (`ResolvedDeck`). Theme colours are parsed from `deck.json` into `ThemeColor`, a plain RGB value. `TarotCore` names no colour of its own: the values are the deck's data, so DS-7 still holds. DesignSystem imports SwiftUI only (SPEC 9.2) and cannot see `ThemeColor`, so a feature copies its channels into DesignSystem's `DeckTint`, which turns them into a colour to draw with (corrected with #28; the module graph is unchanged).
- Validation reports each failing stop by its index in the gradient.

## Options considered

- **Accent against each gradient stop at 3:1 (chosen).** It checks the pair that is actually drawn together, at the ratio WCAG sets for that kind of element, with numbers `TarotCore` already has.
- **Theme colours against the text tokens at 4.5:1 (A11Y-3).** The tokens have no RGB value, and the check would need DesignSystem inside the domain module.
- **Every theme colour against white at 4.5:1.** It invents a text colour and rejects the spec's own example.
- **A contrast policy passed in by the caller.** It leaves the rule undecided and lets the app and the deck tool disagree.

## Consequences

- Section 8.5 says what is checked. The section 8.3 example theme is corrected to one that passes.
- The deck tool (#20) implements the same formula and threshold, and the same fixture (`invalid-low-contrast`) must fail in both.
- Text contrast (A11Y-3) remains DesignSystem's responsibility and is tested there, in both normal and Increase Contrast modes. This rule does not check Increase Contrast.
- Amended for #28: one text check lives in TarotCore beside this rule. `Contrast.TextShade`, `Contrast.minimumTextRatio` (4.5), `Contrast.ratio(of:on:)` and `Contrast.readableShade(on:)` choose white or black for the draw orb's glyph on a deck's accent. The comparison is against fixed white and black, not DesignSystem tokens, and its input is a deck's `ThemeColor`, which only TarotCore can see, so it reuses this rule's luminance formula rather than a second copy of it (dossier for #28, AC8). DesignSystem still owns every other text pairing.
- A deck whose art needs a low-contrast accent cannot ship until its accent or gradient changes.
