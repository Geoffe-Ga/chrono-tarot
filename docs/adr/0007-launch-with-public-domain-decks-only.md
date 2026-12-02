# ADR-0007: Launch with public-domain decks only

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d5-launch-deck`, answered in their own words) |

## Context

The question was what is for sale on day one, and where its art comes from. The recommendation was to build and test the purchase path but sell nothing until version 1.1, to keep the first submission small.

The owner chose otherwise, and set a rule:

> Launch with the Marseilles and Thoth decks with the correct accompanying text. They should both be public domain. If any of the three (RWS on by default) is not public domain don't go with it. Eventually I'd want to do rev share with artists, but just those three for now.

So each of the three decks had to be checked against that rule.

## What the check found

| Deck | Public domain? | Basis |
| --- | --- | --- |
| Waite–Smith, 1909 | Yes, for the original printing | First published in 1909, so public domain in the United States. Pamela Colman Smith died in 1951, so public domain in the UK and EU since 2022. |
| Tarot de Marseille, Conver model | Yes, for the historical prints | Engraved in 1760; the copy held by the Bibliothèque nationale de France was printed between 1809 and 1833. Scans of it are on Wikimedia Commons, marked public domain in France and the United States. |
| Thoth | **No** | The paintings are by Frieda Harris, who died in 1962. They stay in copyright in the UK and EU until the end of 2032. The deck was first published in 1969, which on the usual 95-year term puts it in copyright in the United States until the end of 2064. Ordo Templi Orientis and AGM-Urania are credited as the rights holders. |

These findings rest on secondary sources, listed at the end. They are not legal advice.

## Decision

Version 1.0 ships two decks:

1. **Waite–Smith (1909)**, free and active by default.
2. **A Tarot de Marseille on the Conver model**, for sale as a one-time purchase.

The Thoth deck is not shipped, under the owner's own rule.

## Options considered

- **Sell nothing until 1.1.** The recommendation; not chosen.
- **One historical deck at launch.** What this decision amounts to once Thoth is excluded.
- **A commissioned or licensed deck at launch.** Not chosen. The owner wants revenue sharing with artists later, not now.

## Consequences

### For the Thoth deck

It can return only under a licence from its rights holders. That fits the revenue-share model the owner wants eventually, and it needs no change to the architecture: a deck is content (ADR-0006).

### For the Tarot de Marseille

- It needs its own titles, numbering, and text. It leaves the Fool unnumbered and Death untitled, uses French titles and suit names, and numbers Justice VIII and Strength XI, the reverse of Waite–Smith. Its pip cards carry no scenes and are read by number and suit. The spec's card identity (section 8.1) therefore names positions, and each deck supplies its own numerals and order.
- Only scans of the historical prints may be used. Modern restorations and recolourings, such as the 1930 Grimaud edition or the 1997 Camoin–Jodorowsky deck, may carry their own rights.
- The scans must come from a source that states they are public domain or CC0. The terms on which the national library's own site, Gallica, allows commercial reuse were not confirmed and must be checked before those files are used.

### For the Waite–Smith deck

- The scans must show an identified 1909-era printing, never the 1971 U.S. Games Systems edition, in which that company claims copyright (ADR-0005).
- U.S. Games Systems also claims the names "Rider-Waite" and "Rider" as trademarks. No deck name, screenshot, or listing text uses them. The deck is called Waite–Smith (1909).

### For the release

- The first submission carries an in-app purchase. Apple requires an app's first in-app purchase to be submitted with an app version, so the Marseille deck goes to review with 1.0.
- The paid-apps agreement, tax, and banking details have to be complete in App Store Connect before that submission.
- Every deck's manifest records its provenance: the work, the source of the scans, and the rights basis. Validation fails without it (spec DATA-6).
- A lawyer should confirm the three rights positions before launch. The cost of being wrong is a deck withdrawn from sale.

## Sources

- Waite–Smith: [Wikipedia, Rider–Waite Tarot](https://en.wikipedia.org/wiki/Rider%E2%80%93Waite_Tarot); [sacred-texts.com copyright FAQ](https://sacred-texts.com/tarot/faq.htm); [Global Spiritual Studies](https://globalspiritualstudies.com/is-rider-waite-smith-public-domain/)
- Thoth: [Wikipedia, Thoth Tarot](https://en.wikipedia.org/wiki/Thoth_Tarot); [Collection of Cards, Tarot Copyright Essentials](https://www.collectionofcards.com/2019/03/13/tarot-copyright-essentials/); [In Search of Frieda Harris (University of Bristol)](https://research-information.bris.ac.uk/ws/portalfiles/portal/223752956/In_Search_of_Frieda_Harris_Final_Submission.pdf)
- Marseille: [Wikimedia Commons, scan of the Conver tarot held by the Bibliothèque nationale de France](https://commons.wikimedia.org/wiki/File:Jeu_de_tarot_%C3%A0_enseignes_italiennes_de_Marseille,_dit_%22tarot_Conver%22_-_jeu_de_cartes,_estampe_-_btv1b10520316w_%28038_of_132%29.jpg)
