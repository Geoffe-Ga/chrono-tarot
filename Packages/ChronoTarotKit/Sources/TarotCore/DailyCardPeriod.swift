public import Foundation

/// How long a card of the day is today's card (FR-DAY-1, FR-DAY-2,
/// docs/adr/0032).
///
/// A card belongs to the date it was drawn on, in the zone it was drawn in.
/// It is today's card for the whole of that date, both where it was drawn
/// and where the wearer is now: from the earlier of the two midnights that
/// start the date to the later of the two that end it. So no change of zone
/// alone replaces it:
///
/// - Flown east, the date where the wearer lands may already be the next
///   one. The card stays until its own day has ended where it was drawn.
/// - Flown west, the date starts over. The card stays until the wearer's
///   date passes the card's, so one date never has two cards.
///
/// The start matters only when the watch's clock is set back: a card dated
/// after today is not today's card. It is again once its date comes.
public struct DailyCardPeriod: Hashable, Sendable {
  // MARK: Lifecycle

  /// The period of a card drawn at `drawnAt` in the zone `drawnZone`, for a
  /// wearer who is now in `currentZone`.
  public init(drawnAt: Date, in drawnZone: TimeZone, readIn currentZone: TimeZone) {
    let there = Self.day(holding: drawnAt, in: drawnZone)
    // The middle of the day, so that clocks that change between the two
    // offsets read here never move it to another date.
    let noon = there.start.addingTimeInterval(Self.halfDay)
    let shift = drawnZone.secondsFromGMT(for: noon) - currentZone.secondsFromGMT(for: noon)
    let here = Self.day(holding: noon.addingTimeInterval(Double(shift)), in: currentZone)
    self.start = min(there.start, here.start)
    self.end = max(there.end, here.end)
  }

  // MARK: Public

  /// How far from now a card can have been drawn and still be today's: more
  /// than the longest day, 25 hours, and the widest gap between two zones,
  /// 26 hours, together. A read of the journal needs to look no further.
  public static let reach: TimeInterval = 72 * 3600

  /// The first instant the card is today's.
  public let start: Date

  /// The first instant it no longer is.
  public let end: Date

  /// The draws that can be today's card at `now`: those within ``reach`` of
  /// it. Every reader of the journal asks for these (docs/adr/0032).
  public static func draws(near now: Date) -> Range<Date> {
    now.addingTimeInterval(-reach) ..< now.addingTimeInterval(reach)
  }

  /// Whether the card is today's card at `now`.
  public func contains(_ now: Date) -> Bool {
    start <= now && now < end
  }

  // MARK: Private

  private static let halfDay: TimeInterval = 12 * 3600

  /// The first instant of the date that holds `date` in `zone`, and the
  /// first of the next date. Clocks may change on either.
  private static func day(holding date: Date, in zone: TimeZone) -> (start: Date, end: Date) {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let midnight = calendar.startOfDay(for: date)
    // A day is 23 to 25 hours long, so 36 hours on is always the next day.
    return (midnight, calendar.startOfDay(for: midnight.addingTimeInterval(3 * halfDay)))
  }
}
