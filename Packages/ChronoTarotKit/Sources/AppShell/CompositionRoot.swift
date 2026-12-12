public import DeckLibrary
public import DecksFeature
public import DrawFeature
import DrawService
public import Foundation
import Journal
public import JournalFeature
public import Settings

/// Builds every long-lived object once and hands each to what needs it (ARCH-5).
///
/// The app makes one with `live()`; tests pass a seeded generator, fixture
/// decks, clocks that answer at once, sequential entry ids and a fixed
/// `now`. The draw service saves to the same journal store the Journal area
/// lists, which is how a draw reaches the Journal area without either
/// feature knowing the other (ARCH-1). The one deck library is
/// built here, so every pack is read once per launch (docs/SPEC.md 2.3). So
/// is the one settings store: the Settings screen writes it, and the draw
/// service and Draw read it on every draw.
@MainActor
public final class CompositionRoot {
  // MARK: Lifecycle

  /// Builds the app's objects around `generator`, the decks in `deckSource`,
  /// `settings`, `clock`, which the orb's morph is waited out on,
  /// `turnClock`, which the card's turn is waited out on, `makeID`, which
  /// names each journal entry, and `now`.
  public init(
    generator: any RandomNumberGenerator & Sendable,
    deckSource: any DeckSource,
    settings: any SettingsStore,
    clock: any Clock<Duration>,
    turnClock: any Clock<Duration>,
    makeID: @escaping @Sendable () -> UUID,
    now: @escaping @Sendable () -> Date,
  ) {
    let store = InMemoryJournalStore()
    let service = LibraryDrawService(
      library: DeckLibrary(source: deckSource),
      journal: store,
      generator: generator,
      settings: settings,
      makeID: makeID,
      now: now,
    )
    self.navigation = RootModel()
    self.draw = DrawModel(service: service, settings: settings, clock: clock, turnClock: turnClock)
    self.journal = JournalModel(store: store)
    self.settings = SettingsModel(store: settings)
  }

  // MARK: Public

  /// Which area is on screen.
  public let navigation: RootModel

  /// The Draw area's model.
  public let draw: DrawModel

  /// The Journal area's model.
  public let journal: JournalModel

  /// The Settings screen's model, which Draw presents from its gear.
  public let settings: SettingsModel

  /// What the Journal reloads on: the page on screen and the draws saved.
  /// The root view keys the Journal's load task on it (ARCH-8).
  public var journalReloadKey: JournalReload {
    JournalReload(area: navigation.selectedArea, saves: draw.savedDraws)
  }

  /// Tells Draw whether its page is the one on screen, so its gradient
  /// rests while another page shows (re: #134). The root view calls it at
  /// launch and on every change of page.
  public func notePage() {
    draw.noteOnScreen(navigation.selectedArea == .draw)
  }
}
