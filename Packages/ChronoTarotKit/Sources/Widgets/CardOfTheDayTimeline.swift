public import Foundation
public import Journal
import TarotCore
public import WidgetKit

/// What the card-of-the-day widget shows, when it changes, and when
/// WidgetKit asks again.
///
/// The extension's timeline provider hands it the moment, the wearer's
/// calendar and a read of the journal, and it decides everything else, so
/// the decisions are tested without WidgetKit's context (docs/adr/0028). It
/// can only read: nothing here draws or saves (FR-DAY-3, docs/adr/0033).
/// Which card is today's is the rule Draw uses (docs/adr/0032).
public struct CardOfTheDayTimeline: Sendable {
  // MARK: Lifecycle

  /// A timeline of the cards of the day `dailyCards` reads, for a wearer
  /// whose dates are `calendar`'s, in the zone they are in.
  public init(calendar: Calendar, dailyCards: @escaping ReadDailyCards) {
    self.calendar = calendar
    self.dailyCards = dailyCards
  }

  // MARK: Public

  /// Reads the cards of the day drawn in a range of dates, oldest first, or
  /// says why the journal cannot answer: `JournalReader`'s read.
  public typealias ReadDailyCards = @Sendable (Range<Date>) throws(JournalError) -> [JournalEntry]

  /// The widget's kind: the name WidgetKit reloads its timelines by. It is
  /// stored with every widget a wearer has placed, so it never changes.
  public static let kind = "CardOfTheDay"

  /// What shows before the journal has been read: it claims nothing.
  public static func placeholder(at now: Date) -> CardOfTheDayEntry {
    CardOfTheDayEntry(date: now, content: .unknown)
  }

  /// The entry to show at `now`.
  public func entry(at now: Date) -> CardOfTheDayEntry {
    do {
      return try entry(at: now, among: dailyCards(DailyCardPeriod.draws(near: now)))
    } catch {
      return CardOfTheDayEntry(date: now, content: .unknown)
    }
  }

  /// The timeline from `now`.
  ///
  /// Today's card shows until its day ends, and the invitation from then on,
  /// both handed over now, so the change does not wait for a reload. The day
  /// ends at the next local midnight, or after a flight at the later midnight
  /// Draw also keeps to. The timeline is asked for again then. If the journal
  /// could not be read it is asked for again after ``retryInterval``, since
  /// the wearer may only have to unlock the watch.
  public func timeline(at now: Date) -> Timeline<CardOfTheDayEntry> {
    let cards: [JournalEntry]
    do {
      cards = try dailyCards(DailyCardPeriod.draws(near: now))
    } catch {
      let unknown = CardOfTheDayEntry(date: now, content: .unknown)
      return Timeline(entries: [unknown], policy: .after(now.addingTimeInterval(Self.retryInterval)))
    }
    guard let end = cards.cardOfTheDay(at: now, in: calendar)?.dailyPeriod(in: calendar).end else {
      return Timeline(entries: [entry(at: now, among: cards)], policy: .after(nextDay(after: now)))
    }

    return Timeline(entries: [now, end].map { entry(at: $0, among: cards) }, policy: .after(end))
  }

  /// The mornings from `now` on at which the Smart Stack may bring the
  /// widget forward: those of the coming week on which today's card is not
  /// yet drawn, as far as is known now. If the journal cannot be read there
  /// are none.
  public func invitingMornings(from now: Date) -> [DateInterval] {
    let cards: [JournalEntry]
    do {
      cards = try dailyCards(DailyCardPeriod.draws(near: now))
    } catch {
      return []
    }
    return (0 ..< Self.week).compactMap { morning(daysAfter: $0, now) }.filter { morning in
      morning.end > now && cards.cardOfTheDay(at: max(now, morning.start), in: calendar) == nil
    }
  }

  // MARK: Internal

  /// How long after a read that failed the widget asks again. WidgetKit
  /// allows a widget some 40 to 70 reloads a day.
  static let retryInterval: TimeInterval = 30 * 60

  /// The start of the local day after the one `now` falls on.
  ///
  /// A day is 23 to 25 hours long, so 36 hours after the start of today is
  /// always within tomorrow; the start of that day is the next midnight,
  /// found without an optional the calendar might not answer.
  func nextDay(after now: Date) -> Date {
    let today = calendar.startOfDay(for: now)
    return calendar.startOfDay(for: today.addingTimeInterval(Self.withinTomorrow))
  }

  // MARK: Private

  /// 36 hours, in seconds: past the end of the longest day, short of the
  /// end of the next.
  private static let withinTomorrow: TimeInterval = 36 * 60 * 60

  /// How many mornings are offered at once.
  private static let week = 7

  /// The hours of a morning, on the wearer's clock.
  private static let morningHours = (start: 6, end: 10)

  private let calendar: Calendar
  private let dailyCards: ReadDailyCards

  private func entry(at date: Date, among cards: [JournalEntry]) -> CardOfTheDayEntry {
    let card = cards.cardOfTheDay(at: date, in: calendar).flatMap { CardOfTheDayEntry.Card($0, calendar: calendar) }
    return CardOfTheDayEntry(date: date, content: card.map { .card($0) } ?? .invitation)
  }

  /// The morning of the day `days` after `now`'s, or `nil` if the calendar
  /// cannot say when it is.
  private func morning(daysAfter days: Int, _ now: Date) -> DateInterval? {
    guard
      let day = calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now)),
      let start = calendar.date(bySettingHour: Self.morningHours.start, minute: 0, second: 0, of: day),
      let end = calendar.date(bySettingHour: Self.morningHours.end, minute: 0, second: 0, of: day)
    else {
      return nil
    }

    return DateInterval(start: start, end: end)
  }
}
