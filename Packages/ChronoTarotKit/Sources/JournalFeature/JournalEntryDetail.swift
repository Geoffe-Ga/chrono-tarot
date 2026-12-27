import DesignSystem
import Journal
import TarotCore

/// What entry detail shows of one saved draw (FR-JRN-3): the entry's own
/// snapshot of the card's name, the deck's name and the meaning, never the
/// deck's words now (FR-JRN-10), with its date and time formatted, its
/// orientation, its note, and its art.
struct JournalEntryDetail: Equatable {
  /// The entry shown.
  let entry: JournalEntry

  /// The card's name as VoiceOver reads it: for a card its deck prints
  /// untitled, the position's name rather than the numeral the heading
  /// shows (docs/SPEC.md 8.5).
  let spokenTitle: String

  /// The date and time of the draw, in the zone it was drawn in, formatted
  /// for the locale (NFR-7).
  let date: String

  /// The moon's phase on the day a card of the day was drawn, or `nil` for
  /// an ordinary draw, which carries no stamp (FR-DAY-4).
  var stamp: MoonPhase?

  /// The card's art, or what stands in its place.
  let art: JournalEntryArt

  /// The proportions of the placeholder, width over height: the deck's own
  /// when the Journal knows the deck, so the art arrives in the shape the
  /// placeholder had (re: #190), else a tall card's, as a row's are.
  var placeholderAspectRatio = JournalThumbnail.placeholderAspectRatio

  /// Whether the card was drawn reversed, so its art lies turned a half
  /// turn and the "Reversed" caption shows under its name (owner ruling 3 on
  /// #29).
  var isReversed: Bool {
    entry.orientation == .reversed
  }

  /// The orientation's line in JournalFeature's catalog.
  var orientationCopy: JournalCopy {
    JournalCopy.orientation(entry.orientation)
  }

  /// VoiceOver's label for the card: its spoken name, orientation and
  /// deck, as the entry's row reads it (A11Y-1).
  var accessibilityLabel: String {
    accessibilityLabel(format: JournalEntry.labelCopy(stamp: stamp).string)
  }

  /// The note, without the blank space around it, or `nil` if the entry has
  /// none or only blank space.
  var note: String? {
    entry.trimmedNote
  }

  /// The entry's label laid out by `format`, whose placeholders take the
  /// card's spoken name, its orientation, the deck's name and its stamp, in
  /// that order.
  func accessibilityLabel(format: String) -> String {
    entry.accessibilityLabel(format: format, spokenTitle: spokenTitle, stamp: stamp)
  }

  /// The art as the detail page draws it. Art still being found is a plain
  /// placeholder; a deck that cannot be found leaves a plain placeholder
  /// that VoiceOver reads as `unavailableLabel`; and a found deck's art is
  /// as found, read as `unavailableLabel` too if its image cannot be
  /// decoded.
  /// The placeholders take ``placeholderAspectRatio``.
  func cardDetailArt(unavailableLabel: String) -> CardDetailArt {
    switch art {
    case .finding:
      .placeholder(
        aspectRatio: placeholderAspectRatio,
        isReversed: isReversed,
        tint: [],
        unavailableLabel: nil,
      )

    case let .found(art):
      art.readingGone(as: unavailableLabel)

    case .missing:
      .placeholder(
        aspectRatio: placeholderAspectRatio,
        isReversed: isReversed,
        tint: [],
        unavailableLabel: unavailableLabel,
      )
    }
  }
}
