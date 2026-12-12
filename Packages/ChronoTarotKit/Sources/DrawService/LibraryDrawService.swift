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
public actor LibraryDrawService: CardDrawing {
  // MARK: Lifecycle

  /// A service that draws from `library`'s default deck with `generator`,
  /// reversed only while `settings` has reversals on, saves to `journal`
  /// under an id from `makeID()`, and stamps each draw with `now()`.
  ///
  /// `now` stamps the journal entry and nothing else: the engine never reads
  /// the time (RNG-6). `makeID` names the journal entry and nothing else:
  /// the id is never taken from `generator`, so it cannot change which
  /// cards a seeded generator draws.
  public init(
    library: DeckLibrary,
    journal: any JournalStore,
    generator: any RandomNumberGenerator & Sendable,
    settings: any SettingsStore,
    makeID: @escaping @Sendable () -> UUID,
    now: @escaping @Sendable () -> Date,
  ) {
    self.library = library
    self.journal = journal
    self.generator = generator
    self.settings = settings
    self.makeID = makeID
    self.now = now
  }

  // MARK: Public

  public func activeDeck() async throws(DrawServiceError) -> ResolvedDeck {
    try await fromLibrary { library throws(DeckLibraryError) in try await library.defaultDeck() }
  }

  /// Reversals are read from the settings on every draw, here and not by
  /// the caller, so the interface and, later, intents draw the same way
  /// (docs/SPEC.md 2.3), and a change applies from the next draw.
  public func draw() async throws(DrawServiceError) -> CardDraw {
    let deck = try await activeDeck()
    let reversals = await settings.isOn(.reversals)
    let drawn = DrawEngine.draw(reversals: reversals, using: &generator)
    let card = deck.card(drawn.position)
    // Found before the save, so a draw that is saved can always be shown.
    let imageURL = try await fromLibrary { library throws(DeckLibraryError) in
      try await library.imageURL(.card, at: card.position, inDeck: deck.manifest.id)
    }
    let drawnAt = now()
    var saveError: JournalError?
    do {
      try await journal.append(JournalEntry(
        id: makeID(),
        position: card.position,
        orientation: drawn.orientation,
        cardTitle: card.name,
        drawnAt: drawnAt,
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
      saveError: saveError,
    )
  }

  // MARK: Private

  private let library: DeckLibrary
  private let journal: any JournalStore
  private var generator: any RandomNumberGenerator & Sendable
  private let settings: any SettingsStore
  private let makeID: @Sendable () -> UUID
  private let now: @Sendable () -> Date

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
