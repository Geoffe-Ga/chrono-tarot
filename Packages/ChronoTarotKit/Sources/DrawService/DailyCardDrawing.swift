public import Foundation
public import Journal

/// The card of the day: whether today's card exists, and drawing it
/// (docs/SPEC.md 7.5, docs/adr/0032).
///
/// The journal is the only record of it. Reading and drawing are two calls,
/// so a caller that only wants to show today's card can never draw one
/// (FR-DAY-3). It is a protocol of its own beside ``CardDrawing``, so an
/// intent that makes ordinary draws cannot reach it (FR-DAY-4).
public protocol DailyCardDrawing: Sendable {
  /// Today's card at `now`, for a wearer whose dates are `calendar`'s, or
  /// `nil` if none has been drawn. It never draws and never writes.
  ///
  /// A card whose deck is no longer available is still today's card: it
  /// comes back as the journal holds it, without its art.
  ///
  /// - Throws: why the journal could not be read, in which case nobody knows
  ///   whether today's card exists.
  func cardOfTheDay(now: Date, calendar: Calendar) async throws(JournalError) -> DailyCard?

  /// Draws today's card and saves it as the daily card, or, if today
  /// already has one, answers with that one and draws nothing. Requests made
  /// at once are answered one after another, so they make one card.
  ///
  /// A save that fails is not an error: the card is drawn, and says it was
  /// not saved (FR-DRAW-4). It is then no one's card of the day, since the
  /// journal is the only record.
  ///
  /// - Throws: ``DailyDrawError/journalUnreadable(_:)`` if the journal could
  ///   not say whether today's card exists, or
  ///   ``DailyDrawError/deckUnavailable(_:)`` if the deck could not be
  ///   loaded. Nothing is drawn then.
  func drawCardOfTheDay(now: Date, calendar: Calendar) async throws(DailyDrawError) -> DailyCard
}
