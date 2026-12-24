public import DeckLibrary
public import Foundation
public import Journal
public import Settings
public import TarotCore

/// Draws from the deck library's active deck with the draw engine, then saves
/// to the journal (docs/SPEC.md 9.2).
///
/// The composition root builds one and hands it to everything that draws
/// (ARCH-5), so the interface and, later, intents and widgets draw the same
/// way (docs/SPEC.md 2.3). It holds the generator, so it is an actor: each
/// choice reads the generator without a suspension point inside it.
///
/// The card of the day is drawn the same way, once per local day, with the
/// journal as the only record of it (FR-DAY-1, docs/adr/0032).
public actor LibraryDrawService: CardDrawing, DailyCardDrawing {
  // MARK: Lifecycle

  /// A service that draws from `library`'s active deck with `generator`,
  /// reversed only while `settings` has reversals on, saves to `journal`
  /// under an id from `makeID()`, and stamps each draw with `now()` and the
  /// zone `timeZone()` gives at the time.
  ///
  /// `now` and `timeZone` stamp the journal entry and nothing else: the
  /// engine never reads the time (RNG-6). The zone is read on every draw,
  /// so a draw made after travel records the zone it was made in
  /// (docs/SPEC.md 8.6). `makeID` names the journal entry and nothing else:
  /// the id is never taken from `generator`, so it cannot change which
  /// cards a seeded generator draws.
  public init(
    library: DeckLibrary,
    journal: any JournalStore,
    generator: any RandomNumberGenerator & Sendable,
    settings: any SettingsStore,
    makeID: @escaping @Sendable () -> UUID,
    timeZone: @escaping @Sendable () -> TimeZone,
    now: @escaping @Sendable () -> Date,
  ) {
    self.library = library
    self.journal = journal
    self.generator = generator
    self.settings = settings
    self.makeID = makeID
    self.timeZone = timeZone
    self.now = now
  }

  // MARK: Public

  public func activeDeck() async throws(DrawServiceError) -> ResolvedDeck {
    try await fromLibrary { library throws(DeckLibraryError) in try await library.activeDeck() }
  }

  /// Reversals are read from the settings on every draw, here and not by
  /// the caller, so the interface and, later, intents draw the same way
  /// (docs/SPEC.md 2.3), and a change applies from the next draw.
  ///
  /// The draw carries the saved entry's id, so card detail can add a note
  /// to it, or `nil` when it was not saved.
  ///
  /// The entry saved is an ordinary draw with no note, and keeps the deck's
  /// name, the card's name and its meaning the way up it was drawn, as they
  /// are now (FR-JRN-10).
  public func draw() async throws(DrawServiceError) -> CardDraw {
    try await draw(.ordinary, at: now, in: timeZone)
  }

  public func cardOfTheDay(now: Date, calendar: Calendar) async throws(JournalError) -> DailyCard? {
    let nearby = now.addingTimeInterval(-DailyCardPeriod.reach) ..< now.addingTimeInterval(DailyCardPeriod.reach)
    // The newest, because after a flight west two dates' cards can both be
    // today's, and the newest is the one the wearer last saw.
    let today = try await journal.dailyCards(drawnIn: nearby).last { entry in
      entry.dailyPeriod(in: calendar).contains(now)
    }
    guard let today, let moonPhase = today.moonPhase(in: calendar) else {
      return nil
    }

    return await DailyCard(entry: today, moonPhase: moonPhase, found: deck(of: today))
  }

  /// Each request waits for the one before it to end, and only then asks the
  /// journal whether today's card exists, so the second of two made at once
  /// finds the first one's card. The entry records `calendar`'s zone and
  /// `now`, the same instant the journal was asked about.
  public func drawCardOfTheDay(now: Date, calendar: Calendar) async throws(DailyDrawError) -> DailyCard {
    await dailyTurn()
    defer { endDailyTurn() }
    let held: DailyCard?
    do {
      held = try await cardOfTheDay(now: now, calendar: calendar)
    } catch {
      throw .journalUnreadable(error)
    }
    if let held {
      return held
    }

    do {
      let draw = try await draw(.daily, at: { now }, in: { calendar.timeZone })
      return DailyCard(draw: draw, moonPhase: MoonPhase.on(now, in: calendar))
    } catch {
      switch error {
      case let .deckUnavailable(reason): throw .deckUnavailable(reason)
      }
    }
  }

  // MARK: Internal

  /// How many requests for the card of the day are waiting for the one being
  /// answered. Tests use it to make two at once.
  var waitingForDailyTurn: Int {
    dailyTurns.count
  }

  // MARK: Private

  private let library: DeckLibrary
  private let journal: any JournalStore
  private var generator: any RandomNumberGenerator & Sendable
  private let settings: any SettingsStore
  private let makeID: @Sendable () -> UUID
  private let timeZone: @Sendable () -> TimeZone
  private let now: @Sendable () -> Date

  /// Whether a request for the card of the day is being answered.
  private var isDailyTurnTaken = false

  /// The requests waiting for it to end, in order.
  private var dailyTurns: [CheckedContinuation<Void, Never>] = []

  /// Waits until no other request for the card of the day is being
  /// answered. The wait ends when that request does, whatever became of it.
  ///
  /// It does not end when the waiting task is cancelled. A draw the wearer
  /// asked for is finished even if Draw leaves the screen, and a request with
  /// no turn could only fail, or risk a second card. Tests bound the wait
  /// instead (#228).
  private func dailyTurn() async {
    guard isDailyTurnTaken else {
      isDailyTurnTaken = true
      return
    }

    await withCheckedContinuation { dailyTurns.append($0) }
  }

  /// Hands the turn to the next request waiting, if any.
  private func endDailyTurn() {
    if dailyTurns.isEmpty {
      isDailyTurnTaken = false
    } else {
      dailyTurns.removeFirst().resume()
    }
  }

  /// Draws a card from the active deck and saves it as an entry of `kind`,
  /// stamped with `instant()` and `zone()`, read once the card is chosen.
  private func draw(
    _ kind: JournalEntry.Kind,
    at instant: @Sendable () -> Date,
    in zone: @Sendable () -> TimeZone,
  ) async throws(DrawServiceError) -> CardDraw {
    let deck = try await activeDeck()
    let reversals = await settings.isOn(.reversals)
    let drawn = DrawEngine.draw(reversals: reversals, using: &generator)
    let card = deck.card(drawn.position)
    // Found before the save, so a draw that is saved can always be shown.
    let imageURL = try await fromLibrary { library throws(DeckLibraryError) in
      try await library.imageURL(.card, at: card.position, inDeck: deck.manifest.id)
    }
    let drawnAt = instant()
    let entryID = makeID()
    var saveError: JournalError?
    do {
      try await journal.append(JournalEntry(
        id: entryID,
        position: card.position,
        orientation: drawn.orientation,
        drawnAt: drawnAt,
        timeZoneID: zone().identifier,
        deckID: deck.manifest.id,
        deckName: deck.manifest.name,
        cardTitle: card.name,
        meaning: card.meaning(drawn.orientation).text,
        kind: kind,
        note: nil,
      ))
    } catch {
      saveError = error
    }
    return CardDraw(
      card: card,
      orientation: drawn.orientation,
      deckName: deck.manifest.name,
      theme: deck.manifest.theme,
      imageURL: imageURL,
      aspectRatio: deck.manifest.aspectRatio,
      drawnAt: drawnAt,
      entryID: entryID,
      saveError: saveError,
    )
  }

  /// The deck `entry` was drawn from and the file of its card's art, or
  /// `nil` if they cannot be had. That is no failure of the card's: the
  /// journal keeps its words, and only its art goes (FR-JRN-10), as in the
  /// Journal's entry detail.
  private func deck(of entry: JournalEntry) async -> (deck: ResolvedDeck, imageURL: URL)? {
    do {
      let deck = try await library.deck(id: entry.deckID)
      return try await (deck, library.imageURL(.card, at: entry.position, inDeck: entry.deckID))
    } catch {
      return nil
    }
  }

  /// What `read` gets from the library, with a library failure reported as
  /// the deck being unavailable: one mapping for every read, so each read's
  /// failure is the one the deck-failure tests prove.
  private func fromLibrary<Value>(
    _ read: (DeckLibrary) async throws(DeckLibraryError) -> Value,
  ) async throws(DrawServiceError) -> Value {
    do {
      return try await read(library)
    } catch {
      throw .deckUnavailable(error)
    }
  }
}
