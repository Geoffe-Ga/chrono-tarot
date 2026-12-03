public import DeckLibrary
public import DrawFeature
public import Foundation
import Journal
public import JournalFeature
import TarotCore

/// Builds every long-lived object once and hands each to what needs it (ARCH-5).
///
/// The app makes one with `live()`; tests pass a seeded generator, fixture
/// decks and a fixed `now`. Draw and Journal share one journal store, which is
/// how a draw reaches the Journal area without either feature knowing the
/// other (ARCH-1). The one deck library is built here, so every pack is read
/// once per launch (docs/SPEC.md 2.3).
@MainActor
public final class CompositionRoot {
  // MARK: Lifecycle

  /// Builds the app's objects around `generator`, the decks in `deckSource`, and `now`.
  public init(generator: any RandomNumberGenerator, deckSource: any DeckSource, now: @escaping () -> Date) {
    let store = InMemoryJournalStore()
    let library = DeckLibrary(source: deckSource)
    self.navigation = RootModel()
    self.draw = DrawModel(
      deck: { try await library.defaultDeck() },
      journal: store,
      generator: generator,
      now: now,
    )
    self.journal = JournalModel(store: store)
  }

  // MARK: Public

  /// Which area is on screen.
  public let navigation: RootModel

  /// The Draw area's model.
  public let draw: DrawModel

  /// The Journal area's model.
  public let journal: JournalModel
}
