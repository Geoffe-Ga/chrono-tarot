import DeckLibrary
import Observation
import os
import Settings

/// Which lost deck the wearer has still to be told of (IAP-4, docs/adr/0039):
/// the one they chose, once they no longer own it.
///
/// They are told once for each loss. A deck counts as told when they close
/// the notice, not when it appears, so one the app was closed on shows again.
/// It stops counting once it is owned again, so losing it a second time is
/// told too. Their choice is never changed (docs/adr/0030).
@MainActor
@Observable
final class LostDeckNotice {
  // MARK: Lifecycle

  /// A notice about the decks of `library`, which keeps in `store` which
  /// losses were told. Nothing is read until ``check()``.
  init(library: any DeckChoosing, store: any ListSettingsStore) {
    self.library = library
    self.store = store
  }

  // MARK: Internal

  /// The deck to tell the wearer of, or `nil` for none.
  private(set) var waiting: LostDeck?

  /// How many times the losses told have changed. The view's task that saves
  /// them is keyed on it (ARCH-8).
  private(set) var changes = 0

  /// Reads the decks, and finds which loss, if any, the wearer has still to
  /// be told of. A notice waiting for a deck that is back is dropped.
  ///
  /// A read that failed, as one does while what is owned is unknown
  /// (docs/adr/0037), changes nothing, nor does one whose task was
  /// cancelled: the view then starts another, which may have answered first.
  func check() async {
    await readTold()
    let decks: [CatalogDeck]
    do {
      decks = try await library.decks()
    } catch {
      Self.logger.error("Whether a deck was lost is not known: \(String(describing: error), privacy: .public)")
      return
    }
    guard !Task.isCancelled else {
      return
    }

    let ownedAgain = told.intersection(decks.filter(\.isOwned).map(\.id))
    if !ownedAgain.isEmpty {
      told.subtract(ownedAgain)
      changes += 1
    }
    waiting = lost(among: decks)
  }

  /// The wearer closes the notice of `deck`. It is not shown for that loss
  /// again. Ignored for a deck that is no longer waiting.
  func acknowledge(_ deck: LostDeck) {
    guard waiting == deck else {
      return
    }

    told.insert(deck.id)
    waiting = nil
    changes += 1
  }

  /// Saves which losses were told, if that has changed. One call runs at a
  /// time, and it goes on until what is saved is what is known.
  func save() async {
    guard !isSaving else {
      return
    }

    isSaving = true
    defer { isSaving = false }
    while saved != told {
      let telling = told
      await store.set(.toldLostDecks, to: telling.sorted())
      saved = telling
    }
  }

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "AppShell")

  private let library: any DeckChoosing
  private let store: any ListSettingsStore

  /// The decks whose loss the wearer was told of.
  @ObservationIgnored private var told: Set<String> = []

  /// Those the store holds.
  @ObservationIgnored private var saved: Set<String> = []

  /// Whether the store has been read.
  @ObservationIgnored private var hasReadTold = false

  /// Whether ``save()`` is running.
  @ObservationIgnored private var isSaving = false

  /// Reads which losses were told, once. Another check may have read them
  /// while this one waited, and the wearer may have closed the notice since.
  private func readTold() async {
    guard !hasReadTold else {
      return
    }

    let stored = await Set(store.list(.toldLostDecks))
    guard !hasReadTold else {
      return
    }

    hasReadTold = true
    told = stored
    saved = stored
  }

  /// The chosen deck, if it is not owned and its loss was not told.
  private func lost(among decks: [CatalogDeck]) -> LostDeck? {
    guard
      let deck = decks.first(where: { $0.isChosen && !$0.isOwned }),
      let inUse = decks.first(where: \.isActive),
      !told.contains(deck.id)
    else {
      return nil
    }

    return LostDeck(id: deck.id, name: deck.name, inUse: inUse.name)
  }
}
