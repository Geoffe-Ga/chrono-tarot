public import DeckLibrary
public import Foundation
public import Journal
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
  /// saves to `journal`, and stamps each draw with `now()`.
  ///
  /// `now` stamps the journal entry and nothing else: the engine never reads
  /// the time (RNG-6).
  public init(
    library: DeckLibrary,
    journal: any JournalStore,
    generator: any RandomNumberGenerator & Sendable,
    now: @escaping @Sendable () -> Date,
  ) {
    self.library = library
    self.journal = journal
    self.generator = generator
    self.now = now
  }

  // MARK: Public

  public func activeDeck() async throws(DrawServiceError) -> ResolvedDeck {
    do {
      return try await library.defaultDeck()
    } catch {
      throw .deckUnavailable(error)
    }
  }

  public func draw() async throws(DrawServiceError) -> CardDraw {
    let deck = try await activeDeck()
    let card = deck.card(DrawEngine.choose(using: &generator))
    let drawnAt = now()
    var saveError: JournalError?
    do {
      try await journal.append(JournalEntry(position: card.position, cardTitle: card.name, drawnAt: drawnAt))
    } catch {
      saveError = error
    }
    return CardDraw(card: card, deckName: deck.manifest.name, drawnAt: drawnAt, saveError: saveError)
  }

  // MARK: Private

  private let library: DeckLibrary
  private let journal: any JournalStore
  private var generator: any RandomNumberGenerator & Sendable
  private let now: @Sendable () -> Date
}
