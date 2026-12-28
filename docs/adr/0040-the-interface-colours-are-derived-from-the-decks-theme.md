# ADR-0040: The interface's colours are derived from the deck's theme, and carried in the environment

| | |
| --- | --- |
| **Status** | Accepted; the owner has not ruled on it and may reverse it |
| **Date** | 2026-12-27 |
| **Decided by** | The implementer of #44, recorded for the owner |
| **Extends** | [ADR-0014](0014-check-the-deck-accent-against-its-gradient-in-tarotcore.md), whose 3:1 rule for a manifest stays as it is |

## Context

Choosing a deck recolours the whole interface (DS-6). Before #44 only Draw's orb and gradient followed the deck, in the manifest's own colours.

A valid manifest does not promise that words can be read on those colours. ADR-0014 checks the accent against each gradient stop, at 3:1, and no text. A black accent on a white gradient passes, and leaves Draw's white words on white. Even the colours of today's packs are no ground for the system's white label: white is 2.42:1 on the development pack's gold and 1.77:1 on the test pack's teal.

SwiftUI's `.tint` did the following on the watchOS 26.2 simulator, at 46 mm and at 40 mm. watchOS 27 was not tried.

- **It beats a destructive button's red.** The swipe action, Delete N Entries, Delete All and Delete Entry all took the tint. The confirmation dialog's Delete stayed red.
- **It fills a toolbar button and a sheet's close button** with the tint. The toolbar button's symbol then takes the tint too, and cannot be seen. The close button's cross stays white, which on gold measured 2.3:1.
- **It colours a bordered button's label, on a darker ground of the same colour.** On black the gold label measured 6.0:1. In Draw's detail sheet, whose ground is the blurred card behind it, it measured 3.1:1.
- **It leaves back buttons, page dots and the search field alone.**

## Decision

**TarotCore derives the interface's colours.** `InterfaceColors` darkens each gradient stop until its relative luminance is 0.06 or less, and lightens the accent until its luminance is 0.29 or more, each by the smallest step that gets there. A colour within its limit is not changed, so both of today's packs keep theirs. The lightest darkened stop is the ground of small surfaces such as the keyword chips. At the limits, on opaque colours:

| Pair | Least ratio | Needs |
| --- | --- | --- |
| White on the backdrop or a chip | 9.5 | 4.5 |
| Secondary words, 80% white, on the backdrop | 5.9 | 4.5 |
| The warning orange on the backdrop | 4.6 | 4.5 |
| Black on the tint | 6.8 | 4.5 |
| The tint on black | 6.8 | 4.5 |
| The tint on the backdrop, as the orb | 3.09 | 3 |

Words laid on the backdrop use fixed colours, `onDeck` and `onDeckSecondary`, because the system's semantic colours have no value to compute with. The gradient is drawn with `smoothsColors: false`: no straight mix of two stops is lighter than the lighter one, so the ratios hold between the stops too.

**One value carries them.** DesignSystem's `DeckLook` holds the derived colours. `.deckLook(_:)` puts it in the environment and sets the tint. The root view sets the active deck's, and Draw sets the deck's that it is showing, so a card on show keeps its colours (ADR-0030). With no deck read yet there is no look, and the interface wears the system's colours.

**Each sheet is handed the look itself,** so nothing rests on how watchOS passes the environment to a sheet. The views that present sheets clear their own tint outside them, so the close button stays the system's neutral one. Settings has a navigation stack of its own, which would colour its close button from inside, so it sets the tint on its pages.

**Labels that the tint would spoil have a colour of their own.** A label on the tint, on Buy and Flip, is black. A bordered button's label in a sheet or on Draw's gradient is white. A disabled button keeps the system's label.

**Destructive buttons are pinned to red,** all six, and warnings stay orange, whatever the deck.

**Draw loads its deck when another page needs the colours.** The root asks Draw to load when the active deck changes, and when a page other than Draw is on screen before Draw has read any deck. Otherwise a refund seen from the Journal would leave the old deck's colours, and an app opened on the Journal would have none.

## Alternatives rejected

- **A stricter manifest rule** with the same two limits. It is the least code, and an author would see the problem early. But it reopens ADR-0014, changes the deck tool and its fixtures, and refuses every deck with a light palette.
- **Black or white words for each stop.** One gradient may need both.
- **A scrim behind Draw's words.** It hides the gradient that section 6.3 asks for, and does nothing for the tint.
- **Each model hands its views the theme.** The areas would change as each one's load ended, not together, and a new screen would have to remember to.
- **A close button of our own,** in the deck's colour. The system's reads well as it is.

## Consequences

- **A deck's colours may not be exactly its manifest's.** A violet accent `#7B5CD6` becomes `#9C85E1`. Dark sepia on cream, `#5A3E00` on `#F5E6C8`, becomes `#A2926E` on `#49453C`. A test reports a pack in the repository whose colours move.
- **Glass is measured, not proven.** The ratios above are for opaque colours. No API gives the colour glass ends up as, nor the system's own button grounds, so the release checklist has a person measure them on screenshots with each deck active.
- The widgets, the complications and the control do not follow the deck. They show no deck's name or art, and their extension links no deck (ADR-0028).
