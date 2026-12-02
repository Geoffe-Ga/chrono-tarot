public import Foundation
public import Journal
public import Observation
public import TarotCore

/// The Draw area's state: the card on show and whether it was saved.
///
/// A draw chooses a card with the injected generator, reveals it, then appends
/// it to the journal. This is the tracer's stand-in for the draw engine and
/// DrawService, which replace the choice and the save path (#26).
@MainActor
@Observable
public final class DrawModel {
  // MARK: Lifecycle

  /// Creates a model that draws from `deck` with `generator`, saves to
  /// `journal`, and stamps each entry with `now()`.
  public init(
    deck: Deck,
    journal: any JournalStore,
    generator: any RandomNumberGenerator,
    now: @escaping () -> Date,
  ) {
    self.deck = deck
    self.journal = journal
    self.generator = generator
    self.now = now
  }

  // MARK: Public

  /// The card on show, or `nil` before the first draw.
  public private(set) var revealed: Card?

  /// Whether the card on show reached the journal.
  public private(set) var saveStatus = SaveStatus.notDrawn

  /// Whether a draw has been asked for and has not finished.
  public private(set) var isDrawing = false

  /// Asks for a draw. A request while a draw is in progress is ignored
  /// (FR-DRAW-7). The view answers it with `completeRequestedDraw()`.
  public func requestDraw() {
    isDrawing = true
  }

  /// Draws, if a draw was asked for: chooses a card, reveals it, and saves it.
  ///
  /// If the journal cannot save it, the card stays on show and `saveStatus`
  /// says it was not saved (FR-DRAW-4, ARCH-9).
  public func completeRequestedDraw() async {
    guard isDrawing else {
      return
    }

    let card = deck.cards[Int.random(in: deck.cards.indices, using: &generator)]
    revealed = card
    saveStatus = .saving
    do {
      try await journal.append(JournalEntry(cardID: card.id, cardTitle: card.title, drawnAt: now()))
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

  // MARK: Private

  private let deck: Deck
  private let journal: any JournalStore
  @ObservationIgnored private var generator: any RandomNumberGenerator
  private let now: () -> Date
}
