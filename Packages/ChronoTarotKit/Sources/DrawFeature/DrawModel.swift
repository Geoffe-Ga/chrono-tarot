public import Foundation
public import Journal
public import Observation
public import TarotCore

/// The Draw area's state: the deck, the card on show, and whether it was saved.
///
/// The deck comes from the injected `deck` function, which the composition
/// root points at the deck library, so the feature never imports it (ARCH-1).
/// A draw chooses a card with the injected generator, reveals it, then appends
/// it to the journal. This is the tracer's stand-in for the draw engine and
/// DrawService, which replace the choice and the save path (#26).
@MainActor
@Observable
public final class DrawModel {
  // MARK: Lifecycle

  /// Creates a model that draws from the deck `deck` returns, with
  /// `generator`, saves to `journal`, and stamps each entry with `now()`.
  public init(
    deck: @escaping @Sendable () async throws -> ResolvedDeck,
    journal: any JournalStore,
    generator: any RandomNumberGenerator,
    now: @escaping () -> Date,
  ) {
    self.fetchDeck = deck
    self.journal = journal
    self.generator = generator
    self.now = now
  }

  // MARK: Public

  /// Whether the deck has loaded, and its name once it has.
  public private(set) var deckStatus = DeckStatus.loading

  /// The card on show, or `nil` before the first draw.
  public private(set) var revealed: ResolvedCard?

  /// Whether the card on show reached the journal.
  public private(set) var saveStatus = SaveStatus.notDrawn

  /// Whether a draw has been asked for and has not finished.
  public private(set) var isDrawing = false

  /// The name of the card on show, or `nil` before the first draw.
  public var revealedTitle: String? {
    revealed.map(Self.title)
  }

  /// Whether a draw can be asked for: always, unless the deck failed to load
  /// (FR-DRAW-8). While the deck is still loading a draw waits for it.
  public var canDraw: Bool {
    deckStatus != .failed
  }

  /// Loads the deck, if it has not loaded, so its name or its failure shows
  /// before the first draw. The view calls it each time it appears, so
  /// entering Draw again tries a deck that failed once more, and a success
  /// clears the failure. A tap never does: see `requestDraw()`.
  public func loadDeck() async {
    _ = await currentDeck()
  }

  /// Asks for a draw. A request while a draw is in progress is ignored
  /// (FR-DRAW-7), and so is one after the deck failed to load (FR-DRAW-8).
  /// The view answers it with `completeRequestedDraw()`.
  public func requestDraw() {
    guard canDraw else {
      return
    }

    isDrawing = true
  }

  /// Draws, if a draw was asked for: chooses a card from the deck, reveals
  /// it, and saves it.
  ///
  /// A deck that cannot be loaded reveals nothing, never a stand-in card,
  /// and `deckStatus` says why (FR-DRAW-8). If the journal cannot save the
  /// card, it stays on show and `saveStatus` says it was not saved
  /// (FR-DRAW-4, ARCH-9).
  public func completeRequestedDraw() async {
    guard isDrawing else {
      return
    }
    guard let loaded = await currentDeck() else {
      isDrawing = false
      return
    }

    // A loaded deck always has 78 cards (ResolvedDeck), so the range is never empty.
    let card = loaded.cards[Int.random(in: loaded.cards.indices, using: &generator)]
    revealed = card
    saveStatus = .saving
    do {
      try await journal.append(JournalEntry(position: card.position, cardTitle: Self.title(of: card), drawnAt: now()))
      saveStatus = .saved
    } catch {
      saveStatus = .notSaved
    }
    isDrawing = false
  }

  /// Asks for a draw and completes it.
  public func draw() async {
    requestDraw()
    await completeRequestedDraw()
  }

  // MARK: Internal

  /// The name a card goes by: its title, or, for a card the deck prints
  /// untitled, its numeral, or failing that its position.
  static func title(of card: ResolvedCard) -> String {
    switch card.title {
    case let .titled(title): title
    case .untitled: card.numeral ?? card.position.rawValue
    }
  }

  // MARK: Private

  private let fetchDeck: @Sendable () async throws -> ResolvedDeck
  private let journal: any JournalStore
  @ObservationIgnored private var generator: any RandomNumberGenerator
  private let now: () -> Date
  @ObservationIgnored private var deck: ResolvedDeck?

  /// The deck, fetched the first time it is needed and kept once it loads.
  ///
  /// A fetch that fails is not kept, so the next call tries again, as the
  /// deck library does. A fetch that fails because this task was cancelled,
  /// such as the view's task when Draw disappears mid-load, is not the deck
  /// failing: the status stays as it was.
  private func currentDeck() async -> ResolvedDeck? {
    if let deck {
      return deck
    }

    do {
      let fetched = try await fetchDeck()
      deck = fetched
      deckStatus = .ready(name: fetched.manifest.name)
      return fetched
    } catch {
      if !Task.isCancelled {
        deckStatus = .failed
      }
      return nil
    }
  }
}
