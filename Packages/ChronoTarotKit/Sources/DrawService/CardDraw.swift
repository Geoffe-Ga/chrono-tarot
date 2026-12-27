public import Foundation
public import Journal
public import TarotCore

/// One card drawn, and whether it reached the journal.
public struct CardDraw: Equatable, Sendable {
  // MARK: Lifecycle

  /// A draw of `card`, lying `orientation`, from the deck named `deckName`
  /// whose colours are `theme`, at `drawnAt`, whose art is in `imageURL` at
  /// the deck's `aspectRatio`. `entryID` is the journal entry it was
  /// saved as, and a `saveError` says why it was not saved; `nil` means it
  /// was.
  public init(
    card: ResolvedCard,
    orientation: Orientation,
    deckName: String,
    theme: DeckTheme,
    imageURL: URL,
    aspectRatio: AspectRatio,
    drawnAt: Date,
    entryID: UUID?,
    saveError: JournalError?,
  ) {
    self.card = card
    self.orientation = orientation
    self.deckName = deckName
    self.theme = theme
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.drawnAt = drawnAt
    self.entryID = saveError == nil ? entryID : nil
    self.saveError = saveError
  }

  // MARK: Public

  /// The card drawn.
  public let card: ResolvedCard

  /// Which way up it was drawn: upright unless reversals are on (FR-DRAW-3).
  public let orientation: Orientation

  /// The name of the deck it was drawn from.
  public let deckName: String

  /// The colours of that deck, which tint Draw (DS-6).
  public let theme: DeckTheme

  /// The file of the card's full image, which the reveal shows. The draw
  /// service finds it, so the feature never imports the deck library
  /// (ARCH-1); the view decodes it (DATA-3).
  public let imageURL: URL

  /// The proportions of the deck's card art.
  public let aspectRatio: AspectRatio

  /// When it was drawn, from the injected clock.
  public let drawnAt: Date

  /// The id of the journal entry the draw was saved as, or `nil` if it was
  /// not saved, so card detail can add a note to it (FR-DRAW-6, FR-JRN-4).
  public let entryID: UUID?

  /// Why the draw could not be saved to the journal, or `nil` if it was saved.
  public let saveError: JournalError?

  /// Whether the draw reached the journal.
  public var saved: Bool {
    saveError == nil
  }
}
