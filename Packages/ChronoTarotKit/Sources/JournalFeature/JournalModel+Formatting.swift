import Foundation
import Journal

/// How the Journal formats what it shows: times and dates in the zone each
/// draw was made in, for the wearer's locale (NFR-7), and entry detail.
extension JournalModel {
  /// The time `entry` was drawn, in the zone it was drawn in, in the
  /// locale's short style (NFR-7).
  func time(of entry: JournalEntry, locale: Locale) -> String {
    entry.drawnAt.formatted(Date.FormatStyle(
      date: .omitted,
      time: .shortened,
      locale: locale,
      calendar: calendar,
      timeZone: JournalDay.zone(of: entry, calendar: calendar),
    ))
  }

  /// The detail of the loaded entry with `id`, its date formatted for
  /// `locale`, or `nil` if no loaded entry has it.
  func detail(for id: UUID, locale: Locale) -> JournalEntryDetail? {
    guard let entry = entry(id) else {
      return nil
    }

    return JournalEntryDetail(
      entry: entry,
      spokenTitle: spokenTitle(of: entry),
      date: date(of: entry, locale: locale),
      art: detailArt[id] ?? .finding,
      placeholderAspectRatio: placeholderAspectRatio(for: entry),
    )
  }

  /// The date and time `entry` was drawn, in the zone it was drawn in, in
  /// the locale's abbreviated date and short time (NFR-7).
  func date(of entry: JournalEntry, locale: Locale) -> String {
    entry.drawnAt.formatted(Date.FormatStyle(
      date: .abbreviated,
      time: .shortened,
      locale: locale,
      calendar: calendar,
      timeZone: JournalDay.zone(of: entry, calendar: calendar),
    ))
  }

  /// `day`'s header in `locale`.
  func title(of day: JournalDay, locale: Locale) -> String {
    day.title(locale: locale, calendar: calendar)
  }
}
