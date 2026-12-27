# ADR-0022: List settings sit beside the Bool settings, and Reference reads only them

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it; extended with a third kind by [ADR-0030](0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md) |
| **Date** | 2026-12-12 |
| **Decided by** | The implementer of #35, recorded for the owner |

## Context

Issue #35 shows the cards last viewed at the top of Reference (FR-REF-6). DATA-5 says recently viewed cards are one of the settings: small values in the defaults, behind a typed wrapper. The list has to survive a relaunch mid-reading, and it holds card position identifiers only, never a journal entry (FR-REF-7).

ADR-0020 built the wrapper in its own `Settings` module, and expected FR-REF-6 to "add its values to the same enum". Three facts stand in the way of that.

1. **`Setting` is a set of switches.** `SettingsStore` offers `isOn(_:)` and `set(_:to: Bool)`, and every case is "off until turned on". A list case in it would give `isOn(.recentCards)` no meaning.
2. **Every `Setting` case is pinned `NO` for the UI tests.** `scripts/ci/settings_pins.py` fails the gate unless each case is pinned `-<key> NO` in `XCUIApplication.settingsOff` (QE-8). A list pinned `NO` would not read as a list.
3. **Reference must not read reversals.** ADR-0003 has Reference show both meanings whatever the reversals setting says. Before #35, `ReferenceFeature` could not import `Settings` at all, so that held by the module graph.

## Decision

- `Settings` gains a second, additive API beside the Bool one: a `SettingList` enum (one case, `recentCards`) and a `ListSettingsStore` protocol that reads and writes a whole `[String]` per case. An unset list, or a stored value that is not a list of strings, reads as empty.
- `DefaultsSettingsStore` and `InMemorySettingsStore` conform to both protocols. The Bool API and its callers (the draw service, Draw, the Settings screen) do not change.
- No `SettingList` raw value may be a `Setting` raw value: they share one defaults domain.
- `Package.swift` gives `ReferenceFeature` a second service edge, `Settings`. `ReferenceModel` takes only `any ListSettingsStore`, never `SettingsStore`, so Reference still cannot read a switch. A test pins that Reference shows both meanings with reversals on.
- The composition root's `settings` parameter becomes `any SettingsStore & ListSettingsStore`, and it hands the one store to Reference. Live/ is unchanged: it still passes `DefaultsSettingsStore(defaults: .standard)`.
- The UI tests pin each `SettingList` case empty with `-<key> ()`, which `UserDefaults` reads as an empty array from the argument domain. `settings_pins.py` reads both enums and requires `NO` for each switch, `()` for each list, and no key in both.
- The recents rule lives in ReferenceFeature as a plain `RecentCards` value: most recent first, each card once, at most five (an assumed default on #35). A stored list is cleaned as it is read: unknown identifiers and repeats are dropped and the rest cut to five.

## Options considered

- **An additive list API beside the Bool one (chosen).** Nothing that exists changes, the pin check extends by one kind, and the next list setting is one case.
- **A case in `Setting`, as ADR-0020 expected.** It breaks the pin check and gives `isOn` no meaning for the case.
- **Typed keys for every setting (`SettingKey<Value>`).** It is the general shape, but it rewrites ADR-0020's API and every caller of it, across Draw, Decks and DrawService, for one list. #43's active deck may want it; that is its own decision.
- **A one-off `RecentCardsStore` protocol.** It is smaller, but each later value would add another protocol and another composition-root parameter.

## Consequences

- ADR-0020's expectation that FR-REF-6 joins the `Setting` enum is replaced by this ADR. Its decision, a Settings module over injected defaults, stands.
- #37's one-time migration to the App Group copies each `SettingList` key as well as each `Setting`.
- #43's active deck, a single string, is a third kind. It follows this pattern, a sibling enum and a pin value of its own, or replaces the kinds with typed keys under a new ADR.
- Reference now imports `Settings`. Only the list protocol reaches it, so ADR-0003's guarantee rests on the model's parameter type and its test, no longer on the module graph alone.
