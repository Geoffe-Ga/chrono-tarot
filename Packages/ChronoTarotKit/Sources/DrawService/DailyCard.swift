public import Foundation
import Journal
public import TarotCore

/// A card of the day, just drawn or read back from the journal, with
/// everything Draw shows of it (FR-DAY-1, FR-DAY-4).
public struct DailyCard: Equatable, Sendable {
  // MARK: Lifecycle

  /// The card `draw` just drew, on a day whose moon was in `moonPhase`.
  public init(draw: CardDraw, moonPhase: MoonPhase) {
    let words = draw.card.meaning(draw.orientation)
    self.name = draw.card.name
    self.spokenName = draw.card.spokenName
    self.orientation = draw.orientation
    self.meaning = words.text
    self.deckName = draw.deckName
    self.moonPhase = moonPhase
    self.entryID = draw.entryID
    self.note = nil
    self.deck = Deck(
      theme: draw.theme,
      imageURL: draw.imageURL,
      aspectRatio: draw.aspectRatio,
      keywords: words.keywords,
    )
    self.isNew = true
  }

  /// The card `entry` saved, its words as they were when it was drawn
  /// (FR-JRN-10), stamped with `moonPhase`. `found` is its deck and the file
  /// of its art, or `nil` if the deck is no longer available.
  init(entry: JournalEntry, moonPhase: MoonPhase, found: (deck: ResolvedDeck, imageURL: URL)?) {
    self.name = entry.cardTitle
    self.spokenName = found.map { entry.spokenTitle(in: $0.deck) } ?? entry.cardTitle
    self.orientation = entry.orientation
    self.meaning = entry.meaning
    self.deckName = entry.deckName
    self.moonPhase = moonPhase
    self.entryID = entry.id
    self.note = entry.note
    self.deck = found.map { source in
      Deck(
        theme: source.deck.manifest.theme,
        imageURL: source.imageURL,
        aspectRatio: source.deck.manifest.aspectRatio,
        keywords: source.deck.card(entry.position).meaning(entry.orientation).keywords,
      )
    }
    self.isNew = false
  }

  // MARK: Public

  /// What a card shows that only its deck knows, because the journal does
  /// not keep it.
  public struct Deck: Equatable, Sendable {
    /// The deck's colours.
    public let theme: DeckTheme

    /// The file of the card's full image.
    public let imageURL: URL

    /// The proportions of the deck's card art.
    public let aspectRatio: AspectRatio

    /// The card's keywords the way up it was drawn.
    public let keywords: [String]
  }

  /// The name the card shows.
  public let name: String

  /// The name VoiceOver reads (docs/SPEC.md 8.5).
  public let spokenName: String

  /// Which way up it was drawn.
  public let orientation: Orientation

  /// The meaning that way up, as it was when the card was drawn.
  public let meaning: String

  /// The deck's name when the card was drawn.
  public let deckName: String

  /// The moon's phase on the day it was drawn: its stamp (FR-DAY-4).
  public let moonPhase: MoonPhase

  /// The journal entry it is saved as, or `nil` if it could not be saved.
  public let entryID: UUID?

  /// Its note, or `nil` for none.
  public let note: String?

  /// What its deck adds, or `nil` if the deck is no longer available.
  public let deck: Deck?

  /// Whether this request drew it, rather than finding it in the journal.
  public let isNew: Bool

  /// Whether the journal holds it.
  public var saved: Bool {
    entryID != nil
  }
}
