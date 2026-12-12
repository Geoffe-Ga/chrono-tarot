public import Foundation
public import Journal

// MARK: - JournalDay

/// One day of the journal: the entries drawn on one date, newest first
/// (FR-JRN-1).
///
/// An entry's date is read in the zone it was drawn in (docs/SPEC.md 8.6),
/// never the watch's zone now, so an entry drawn just after midnight in
/// Tokyo stays on its Tokyo date after the wearer flies to London.
public struct JournalDay: Identifiable, Hashable, Sendable {
  // MARK: Lifecycle

  /// The day `key`, holding `entries`, newest first, which are never empty.
  private init(key: Key, entries: [JournalEntry], calendar: Calendar) {
    self.key = key
    self.entries = entries
    let newest = entries[0]
    self.zone = Self.zone(of: newest, calendar: calendar)
    self.anchor = newest.drawnAt
  }

  // MARK: Public

  /// A date as a calendar names it: its year, month and day. It is the
  /// section's identity, so a day keeps its place in the list across
  /// reloads, however many entries are added before it.
  public struct Key: Hashable, Comparable, Sendable {
    /// The year.
    public let year: Int

    /// The month of the year, from 1.
    public let month: Int

    /// The day of the month, from 1.
    public let day: Int

    public static func < (lhs: Self, rhs: Self) -> Bool {
      (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
  }

  /// The day's date.
  public let key: Key

  /// The entries drawn on the day, newest first.
  public let entries: [JournalEntry]

  public var id: Key {
    key
  }

  /// `entries` grouped by the date each was drawn on, in the zone it
  /// recorded, as `calendar` reckons dates. An entry whose zone this version
  /// does not know is dated in `calendar`'s own zone.
  ///
  /// Each date has one section, even when travel interleaves its entries
  /// with another date's by instant. Sections run newest date first, and the
  /// entries within one newest first.
  public static func group(_ entries: [JournalEntry], calendar: Calendar) -> [JournalDay] {
    var days: [Key: [JournalEntry]] = [:]
    for entry in entries.sorted(by: { $1.precedes($0) }) {
      days[key(of: entry, calendar: calendar), default: []].append(entry)
    }
    return days
      .map { JournalDay(key: $0.key, entries: $0.value, calendar: calendar) }
      .sorted { $0.key > $1.key }
  }

  // MARK: Internal

  /// The zone the day's date is read in: its newest entry's.
  let zone: TimeZone

  /// An instant on the day: its newest entry's.
  let anchor: Date

  /// The zone `entry` was drawn in, or `calendar`'s if this version does
  /// not know it.
  static func zone(of entry: JournalEntry, calendar: Calendar) -> TimeZone {
    TimeZone(identifier: entry.timeZoneID) ?? calendar.timeZone
  }

  /// The date `entry` was drawn on, in the zone it was drawn in.
  static func key(of entry: JournalEntry, calendar: Calendar) -> Key {
    var local = calendar
    local.timeZone = zone(of: entry, calendar: calendar)
    return Key(
      year: local.component(.year, from: entry.drawnAt),
      month: local.component(.month, from: entry.drawnAt),
      day: local.component(.day, from: entry.drawnAt),
    )
  }

  /// The day's header: its date in the locale's abbreviated style, year
  /// included (NFR-7).
  func title(locale: Locale, calendar: Calendar) -> String {
    anchor.formatted(Date.FormatStyle(
      date: .abbreviated,
      time: .omitted,
      locale: locale,
      calendar: calendar,
      timeZone: zone,
    ))
  }
}
