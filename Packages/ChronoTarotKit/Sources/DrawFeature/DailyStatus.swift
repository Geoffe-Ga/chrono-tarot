public import TarotCore

/// What Draw knows about today's card (FR-DAY-1, docs/adr/0032).
public enum DailyStatus: Hashable, Sendable {
  /// The journal has not answered yet, or could not be read, so whether
  /// today has a card is not known. Draw then claims neither.
  case unknown

  /// Today has no card yet, so Draw invites the wearer to draw it (FR-DAY-3).
  case invitation

  /// Today's card is in the journal, drawn on a day with this moon.
  case drawn(MoonPhase)
}
