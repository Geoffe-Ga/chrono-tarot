# Card text style guide

**Status:** accepted. The owner approved this guide, with its length limits and the Major Arcana text, on 2026-12-27 (#106).

This guide is for anyone writing or editing ChronoTarot's card text: the base text in `Decks/base-text.json` (docs/SPEC.md 8.2) and any deck's text overrides, such as the Tarot de Marseille's (ADR-0007). ADR-0004 asks for it. Card text is drafted to this guide, then checked by a reviewer who did not draft it ([ADR-0038](adr/0038-later-card-text-ships-without-the-owners-review.md)).

The rules a test can measure are checked by `Packages/ChronoTarotKit/Tests/TarotCoreTests/DecksBaseTextTests.swift`. The rest are for the writer and the reviewer.

## Voice

The app is a reference and a ritual, not an oracle (SPEC 6.6). The text says what a card has meant to readers. It does not say what will happen to the person holding it.

- **Describe, never predict.** "Traditionally associated with…" sets the tone. It is not a prefix every meaning must start with. Vary the opening: "Long linked with…", "Read in tradition as…", "The card is read as…".
- **Write about the card, not to the reader.** No second person: no "you", "your" or "you’ll". The reader decides what the card means for them.
- **No future tense.** No "will" or "shall", and no "destined", "fated", "guaranteed" or "certainly". Use "willpower" or "intent" for the noun.
- **No health or money claims.** Nothing about illness, cures, diagnoses, investments or winnings. A card may speak of rest, comfort, or material security. It never promises them.
- **No fortune-telling vocabulary.** No "predict", "foretell" or "fortune-telling". "Wheel of Fortune" is a title, and "fortune" may be a keyword.
- **Warm and plain.** Short words, concrete images and no jargon. Write as a knowledgeable friend would, never as a judge. Even the hardest cards (Death, the Tower, the Devil) are described calmly, without menace.
- **Name the picture sparingly.** One detail of the traditional image, such as the Hermit’s lantern, can anchor a meaning. Do not describe the whole card: the art is on screen.

## Tense and grammar

- Present tense throughout.
- British spelling, as in the rest of the repository: "judgement", "favouring", "recognising".
- The serial comma: "courage, patience, and inner strength".
- Sentence case. Only titles and the card names inside the text take capitals.

## Fields and length limits

The spec sets no numbers, so this guide does. The limits below are counted in characters, meaning user-perceived characters (grapheme clusters), with spaces. On the smallest supported watch, body text fits roughly 18 to 22 characters to a line, so a 280-character meaning is about 13 to 16 lines: two turns of the Digital Crown.

| Field | Limit | Form |
| --- | --- | --- |
| `title` | at most 20 characters | The card’s name, such as "The High Priestess". No numeral: the numeral is a separate field that comes from the standard order (FR-REF-3). The Major Arcana show Roman numerals, with 0 for the Fool, and minor cards show none. |
| `summary` | at most 40 characters | A phrase in sentence case with no full stop, for small surfaces such as a journal row: "Beginnings taken on trust". |
| `upright`, `reversed` | 140 to 280 characters, one to three sentences | Full sentences, each ending with a full stop. |
| each keyword | at most 20 characters, one to three words | See [Keywords](#keywords). |

The longest Major Arcana title is "The High Priestess" at 18 characters. The longest minor title, "Knight of Pentacles", is 19.

## Keywords

These follow SPEC 8.2 and 8.5, and fix the faults of section 2.3, where keywords were split from sentences by machine.

- Three to six keywords for each orientation.
- One to three words each.
- Unique within a card, across both orientations, ignoring case and spacing. A word may appear in one keyword and inside a longer one ("values" and "misaligned values"), but no keyword may repeat another.
- Lower case, using only letters, spaces, hyphens and the typographic apostrophe (’).
- Each keyword is chosen as a keyword: a noun or a short noun phrase that stands on its own ("inner strength", "turning point"). It is never a fragment cut from the meaning.
- Reversed keywords name the reversed themes. They are not the upright keywords with "no" or "lack of" in front, unless that is the clearest wording ("lack of closure").

## Reversed meanings

A reversed card is not simply the opposite of the upright one. Reversed meanings are written as:

- **Blocked or delayed:** the upright energy is present but held back (the World: "nearly whole but lacks a final step").
- **Excess or imbalance:** the upright quality pushed too far (the Emperor: "authority gone rigid").
- **Turned inward:** the theme is felt privately rather than shown (the Tower: "a change that unfolds inwardly").
- **Released:** for a card whose upright meaning is a constraint, the reversal can loosen it (the Devil).

Start by marking the orientation: "Reversed, …", "When reversed, …" or "Upside down, …". The reversed meaning is as calm and descriptive as the upright one. It never catastrophises and never predicts.

## Inclusive language

- The text is for anyone. It assumes nothing about the reader’s gender, relationships, body, faith, ability, or circumstances.
- A figure in the traditional art may be called "she" or "he" when describing the picture ("the Empress … generous with what she has"). The meaning itself applies to everyone.
- No idioms that use disability as a metaphor: no "blind to", "lame", "crippled", "crazy" or "insane".
- No religious claims. The Hierophant is described as tradition and teaching, Judgement as an awakening, and neither as doctrine.

## Typography

- The typographic apostrophe (’), never the straight one (').
- No quotation marks of any kind in card text. Card text never quotes a source.
- One space between words, no leading or trailing spaces.
- A colon may introduce a list inside a sentence. Prefer full stops to semicolons.

## Sources

Owner ruling, 2026-12-04 (#23):

- **Public-domain works only.** For example, A. E. Waite, *The Pictorial Key to the Tarot* (1910), and S. L. MacGregor Mathers, *The Tarot: Its Occult Signification, Use in Fortune-Telling, and Method of Play* (1888). Modern copyrighted books are not consulted.
- **Paraphrase in the project’s own words. Never quote.** No sentence or keyword list is copied from a source, including a public-domain one. ADR-0004 defers using Waite’s wording, and it stays deferred.
- **Never reuse Wrist Arcana’s text** (ADR-0004, CLAUDE.md non-negotiable 4).
- **No "Rider".** Text and names never use "Rider" or "Rider-Waite"; the deck is Waite–Smith (ADR-0007).
- **Name the sources.** Each group’s pull request names, card by card, the public-domain source the draft leaned on, so the reviewer can check the tradition (ADR-0038). Where a draft follows a theme the cited source does not give, the note says so.
- **Check for copying.** Before review, compare the draft with the sources it names and confirm that it shares no run of five or more consecutive words with them.

Card text is licensed CC BY 4.0, as recorded separately (#105).

## Review

The owner approved the Major Arcana text. Later text does not wait for the owner ([ADR-0038](adr/0038-later-card-text-ships-without-the-owners-review.md)).

1. The text for a group (one suit, or one deck's overrides) arrives in a pull request, drafted to this guide. A pull request may hold more than one group, with a commit for each.
2. The pull request lists every card with its source note.
3. A reviewer who did not draft the text checks each card against its sources and this guide. The pull request says what the review changed.
4. The pull request merges once that review and every check pass.
5. The app reads `Decks/base-text.json` only once all 78 positions are there (#24, #25).
