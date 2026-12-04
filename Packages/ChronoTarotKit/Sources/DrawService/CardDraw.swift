public import Foundation
public import Journal
public import TarotCore

/// One card drawn, and whether it reached the journal.
public struct CardDraw: Equatable, Sendable {
  // MARK: Lifecycle

  /// A draw of `card` from the deck named `deckName` at `drawnAt`. A
  /// `saveError` says why it was not saved; `nil` means it was.
  public init(card: ResolvedCard, deckName: String, drawnAt: Date, saveError: JournalError?) {
    self.card = card
    self.deckName = deckName
    self.drawnAt = drawnAt
    self.saveError = saveError
  }

  // MARK: Public

  /// The card drawn.
  public let card: ResolvedCard

  /// The name of the deck it was drawn from.
  public let deckName: String

  /// When it was drawn, from the injected clock.
  public let drawnAt: Date

  /// Why the draw could not be saved to the journal, or `nil` if it was saved.
  public let saveError: JournalError?

  /// Whether the draw reached the journal.
  public var saved: Bool {
    saveError == nil
  }
}
