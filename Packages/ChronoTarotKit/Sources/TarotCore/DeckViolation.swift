/// One way a deck pack breaks a rule of docs/SPEC.md 8.5. Each case names the
/// rule and, where the rule is about a card, the card's position.
public enum DeckViolation: Hashable, Sendable {
  // MARK: Exactly 78 cards

  /// The base text has no entry for this position.
  case missingBaseText(CardPosition)

  // MARK: Every image and thumbnail exists; no orphan files

  /// The pack lacks this card image or thumbnail, a path such as `cards/major.05.heic`.
  case missingFile(String)

  /// The pack holds this file, which no position names.
  case orphanFile(String)

  // MARK: Non-empty title, meanings and keywords after layering

  /// The card's title is blank. A deck that prints no title says so with `null`.
  case blankTitle(CardPosition)

  /// The card's meaning in this orientation is blank.
  case blankMeaning(CardPosition, Orientation)

  /// The card has fewer than three or more than six keywords in this orientation.
  case keywordCount(CardPosition, Orientation)

  // MARK: Keywords are short and unique within a card

  /// This keyword of the card has no words, or more than three.
  case keywordLength(CardPosition, String)

  /// This keyword repeats an earlier keyword of the card, ignoring case and spacing.
  case duplicateKeyword(CardPosition, String)

  // MARK: Preview cards, and the product identifier

  /// The deck previews no cards.
  case noPreviewCards

  /// The premium deck's product identifier is blank.
  case blankProductID

  // MARK: Provenance

  /// This field of the provenance record is blank.
  case blankProvenance(ProvenanceField)

  // MARK: Theme contrast

  /// The accent falls below ``Contrast/minimumAccentRatio`` against the
  /// gradient stop at this index.
  case lowAccentContrast(gradientStop: Int)
}
