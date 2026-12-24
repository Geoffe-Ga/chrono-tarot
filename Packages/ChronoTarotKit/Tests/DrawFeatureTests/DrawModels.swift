import DeckLibrary
import DrawService
import Foundation
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// Draw models over the real draw service, seeded with 7, stamped with a
/// fixed `now`, on a clock that answers at once, and with settings in memory,
/// all off unless a test turns them on, for the tests of the model and its
/// screens.
@MainActor
enum DrawModels {
  /// The instant every draw is stamped with.
  nonisolated static let now = Date(timeIntervalSince1970: 1_800_000_000)

  /// A fixed Gregorian calendar in GMT (ARCH-6, QE-7).
  nonisolated static let calendar: Calendar = {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = .gmt
    return gregorian
  }()

  /// A model that draws from the 78-card fixture pack, saves to `journal`,
  /// reads `settings`, announces into `log`, and waits out the reveal on
  /// `clock`, and the card's turn on `turnClock` if one is given.
  static func fixture(
    journal: any JournalStore = InMemoryJournalStore(),
    settings: any SettingsStore = InMemorySettingsStore(),
    log: AnnouncementLog = AnnouncementLog(),
    clock: any Clock<Duration> = ImmediateClock(),
    turnClock: (any Clock<Duration>)? = nil,
    now: @escaping @Sendable () -> Date = { now },
  ) throws -> DrawModel {
    try over(
      FixtureDeckSource.fixtures("fixture-deck"),
      journal: journal,
      settings: settings,
      log: log,
      clock: clock,
      turnClock: turnClock,
      now: now,
    )
  }

  /// A model whose decks come from `source`, which saves to `journal`, reads
  /// `settings`, announces into `log`, and waits out the reveal on `clock`,
  /// and the card's turn on `turnClock` if one is given. `now` is the time
  /// for the card of the day. The model and its service read the same
  /// settings, as in the app.
  static func over(
    _ source: any DeckSource,
    journal: any JournalStore = InMemoryJournalStore(),
    settings: any SettingsStore = InMemorySettingsStore(),
    log: AnnouncementLog = AnnouncementLog(),
    clock: any Clock<Duration> = ImmediateClock(),
    turnClock: (any Clock<Duration>)? = nil,
    now: @escaping @Sendable () -> Date = { now },
  ) -> DrawModel {
    DrawModel(
      service: service(over: source, journal: journal, settings: settings),
      settings: settings,
      clock: clock,
      now: now,
      calendar: calendar,
      turnClock: turnClock,
      announce: log.record,
    )
  }

  /// A model over `service`, a test's own, which reads `settings` and
  /// announces into `log`.
  static func serving(
    _ service: any CardDrawing & DailyCardDrawing,
    settings: any SettingsStore = InMemorySettingsStore(),
    log: AnnouncementLog = AnnouncementLog(),
  ) -> DrawModel {
    DrawModel(
      service: service,
      settings: settings,
      clock: ImmediateClock(),
      now: { now },
      calendar: calendar,
      announce: log.record,
    )
  }

  /// Has the wearer draw today's card with `model`, from the invitation, and
  /// turns it face up.
  static func drawDaily(by model: DrawModel) async throws {
    await model.refreshCardOfTheDay()
    try #require(model.dailyStatus == .invitation)
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    await model.finishReveal()
  }

  /// The real draw service over `source`, `journal` and `settings`, seeded
  /// with 7.
  static func service(
    over source: any DeckSource,
    journal: any JournalStore = InMemoryJournalStore(),
    settings: any SettingsStore = InMemorySettingsStore(),
  ) -> LibraryDrawService {
    service(over: DeckLibrary(source: source), journal: journal, settings: settings)
  }

  /// The same service over `library`, for a test that watches the library
  /// too.
  static func service(
    over library: DeckLibrary,
    journal: any JournalStore = InMemoryJournalStore(),
    settings: any SettingsStore = InMemorySettingsStore(),
  ) -> LibraryDrawService {
    LibraryDrawService(
      library: library,
      journal: journal,
      generator: SeededGenerator(seed: 7),
      settings: settings,
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { now },
    )
  }

  /// The journal entry the service saves as its draw number `number`, of
  /// `card` lying upright from the fixture deck: every field of
  /// docs/SPEC.md 8.6, as the draw left it.
  static func entry(_ number: UInt64, of card: ResolvedCard) -> JournalEntry {
    JournalEntry(
      id: SequentialIDs.id(number),
      position: card.position,
      orientation: .upright,
      drawnAt: now,
      timeZoneID: "GMT",
      deckID: "fixture-deck",
      deckName: "Fixture Deck",
      cardTitle: card.name,
      meaning: card.upright.text,
      kind: .ordinary,
      note: nil,
    )
  }

  /// A model with no deck to draw from: the source holds no pack.
  static func failing(
    journal: any JournalStore = InMemoryJournalStore(),
    log: AnnouncementLog = AnnouncementLog(),
  ) -> DrawModel {
    over(FixtureDeckSource(packs: []), journal: journal, log: log)
  }

  /// Draws with `model` until a card comes up reversed, and returns it: still
  /// turning over, or revealed under quick reveal.
  ///
  /// The search always ends the same way. The service's generator is seeded
  /// with 7, so every run draws the same cards in the same orientations, and
  /// seed 7 turns up a reversed card within the first few draws; ten is a
  /// bound, never a retry. A change that stops it turning up fails the
  /// `#require` on every run rather than now and then.
  static func firstReversed(by model: DrawModel) async throws -> CardDetail {
    for _ in 0 ..< 10 {
      await model.draw()
      if let card = model.revealedCard, card.orientation == .reversed {
        return card
      }
      model.returnToDrawControl()
    }
    return try #require(nil as CardDetail?, "seed 7 should turn up a reversed card within ten draws")
  }
}
