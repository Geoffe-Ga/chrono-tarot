import Foundation
import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// The journal groups each entry under the day it was drawn on in the zone
/// it was drawn in, so travel never moves an entry to another day
/// (docs/SPEC.md 8.6, FR-JRN-1).
struct JournalDayTests {
  /// A gregorian calendar in the zone `identifier`.
  static func calendar(_ identifier: String) throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: identifier))
    return calendar
  }

  /// The date `year`-`month`-`day`.
  static func key(_ year: Int, _ month: Int, _ day: Int) -> JournalDay.Key {
    JournalDay.Key(era: 1, year: year, month: month, isLeapMonth: false, day: day)
  }

  /// The entry numbered `number`, drawn `seconds` after 1970 in the zone `zone`.
  static func entry(_ number: UInt64, at seconds: TimeInterval, in zone: String) -> JournalEntry {
    JournalEntry.fixture(id: SequentialIDs.id(number), drawnAt: Date(timeIntervalSince1970: seconds), timeZoneID: zone)
  }

  /// 2026-12-12T15:30:00Z: 00:30 on 13 December in Tokyo, 15:30 on 12
  /// December in London. The two zones disagree on the date, so grouping by
  /// the watch's zone would put it under the 12th.
  @Test
  func `an entry drawn at 00:30 in Tokyo stays on its Tokyo date when the watch is in London`() throws {
    let london = try Self.calendar("Europe/London")
    let entry = JournalEntry.fixture(drawnAt: Date(timeIntervalSince1970: 1_797_089_400), timeZoneID: "Asia/Tokyo")

    let days = JournalDay.group([entry], calendar: london)

    #expect(days.map(\.key) == [Self.key(2026, 12, 13)])
    #expect(days.first?.entries == [entry])
  }

  @Test
  func `entries either side of midnight in one zone fall on two days, the newer first`() throws {
    let london = try Self.calendar("Europe/London")
    let before = Self.entry(1, at: 1_797_033_540, in: "Europe/London") // 23:59 on 11 December
    let after = Self.entry(2, at: 1_797_033_660, in: "Europe/London") // 00:01 on 12 December

    let days = JournalDay.group([before, after], calendar: london)

    #expect(days.map(\.key) == [Self.key(2026, 12, 12), Self.key(2026, 12, 11)])
    #expect(days.map(\.entries) == [[after], [before]])
  }

  /// London's clocks go forward at 01:00 GMT on 29 March 2026, so the day
  /// is 23 hours long, and 23:30 UTC that evening is already 00:30 on the
  /// 30th in London.
  @Test
  func `a day on which the clocks change keeps every entry of its date, and only those`() throws {
    let london = try Self.calendar("Europe/London")
    let early = Self.entry(1, at: 1_774_744_200, in: "Europe/London") // 00:30 GMT on the 29th
    let late = Self.entry(2, at: 1_774_823_400, in: "Europe/London") // 23:30 BST on the 29th
    let next = Self.entry(3, at: 1_774_827_000, in: "Europe/London") // 00:30 BST on the 30th

    let days = JournalDay.group([early, late, next], calendar: london)

    #expect(days.map(\.key) == [Self.key(2026, 3, 30), Self.key(2026, 3, 29)])
    #expect(days.map(\.entries) == [[next], [late, early]])
  }

  /// A flight from Tokyo to London interleaves two dates by instant. Each
  /// date still has one section, and the sections run newest date first.
  @Test
  func `entries from two zones that interleave by instant share one section per date`() throws {
    let london = try Self.calendar("Europe/London")
    let tokyoFirst = Self.entry(1, at: 1_797_089_400, in: "Asia/Tokyo") // 00:30 on 13 December in Tokyo
    let london12th = Self.entry(2, at: 1_797_091_200, in: "Europe/London") // 16:00 on 12 December in London
    let tokyoSecond = Self.entry(3, at: 1_797_093_000, in: "Asia/Tokyo") // 01:30 on 13 December in Tokyo

    let days = JournalDay.group([london12th, tokyoFirst, tokyoSecond], calendar: london)

    #expect(days.map(\.key) == [Self.key(2026, 12, 13), Self.key(2026, 12, 12)])
    #expect(days.map(\.entries) == [[tokyoSecond, tokyoFirst], [london12th]])
  }

  @Test(arguments: [("Asia/Tokyo", 13), ("Europe/London", 12)])
  func `an entry whose zone is unknown is dated in the calendar's zone`(zone: String, day: Int) throws {
    let entry = Self.entry(1, at: 1_797_089_400, in: "Mars/Olympus_Mons")

    let days = try JournalDay.group([entry], calendar: Self.calendar(zone))

    #expect(days.map(\.key) == [Self.key(2026, 12, day)])
  }

  @Test
  func `entries at the same instant are listed newest id first, the reverse of the journal's order`() throws {
    let london = try Self.calendar("Europe/London")
    let low = Self.entry(1, at: 1_797_091_200, in: "Europe/London")
    let high = Self.entry(2, at: 1_797_091_200, in: "Europe/London")

    #expect(JournalDay.group([low, high], calendar: london).map(\.entries) == [[high, low]])
  }

  /// A day is identified by its date, never by its place in the list, so
  /// SwiftUI keeps it when a reload adds a newer day above it.
  @Test
  func `a day's identity is its date, whatever is added around it`() throws {
    let london = try Self.calendar("Europe/London")
    let old = Self.entry(1, at: 1_797_033_540, in: "Europe/London")
    let new = Self.entry(2, at: 1_797_091_200, in: "Europe/London")

    let before = JournalDay.group([old], calendar: london)
    let after = JournalDay.group([old, new], calendar: london)

    #expect(before.map(\.id) == [Self.key(2026, 12, 11)])
    #expect(after.map(\.id) == [Self.key(2026, 12, 12), Self.key(2026, 12, 11)])
  }

  @Test
  func `nothing to group gives no days`() throws {
    #expect(try JournalDay.group([], calendar: Self.calendar("Europe/London")).isEmpty)
  }

  @Test
  func `a key orders by year, then month, then day`() {
    #expect(Self.key(2025, 12, 31) < Self.key(2026, 1, 1))
    #expect(Self.key(2026, 1, 31) < Self.key(2026, 2, 1))
    #expect(Self.key(2026, 2, 1) < Self.key(2026, 2, 2))
    let day = Self.key(2026, 2, 2)
    #expect(!(day < Self.key(2026, 2, 2)), "a date is not before itself")
  }

  /// The header reads the date in the zone its entries were drawn in, so a
  /// Tokyo day is titled with its Tokyo date on a watch in London (NFR-7).
  @Test
  func `a day's header is its date in the locale's abbreviated style, in its entries' zone`() throws {
    let london = try Self.calendar("Europe/London")
    let entry = Self.entry(1, at: 1_797_089_400, in: "Asia/Tokyo")
    let day = try #require(JournalDay.group([entry], calendar: london).first)

    #expect(day.title(locale: Locale(identifier: "en_US"), calendar: london) == "Dec 13, 2026")
    #expect(day.title(locale: Locale(identifier: "en_GB"), calendar: london) == "13 Dec 2026")
  }

  /// Heisei 1 and Reiwa 1 both have a 1 May, thirty years apart. A day is
  /// named by its era too, so they stay two days.
  @Test
  func `days with the same year, month and day in two Japanese eras are two days`() throws {
    var japanese = Calendar(identifier: .japanese)
    japanese.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
    let heisei = Self.entry(1, at: 610_021_800, in: "Asia/Tokyo") // 1989-05-01 19:30 JST
    let reiwa = Self.entry(2, at: 1_556_681_400, in: "Asia/Tokyo") // 2019-05-01 12:30 JST

    let days = JournalDay.group([heisei, reiwa], calendar: japanese)

    #expect(days.map(\.entries) == [[reiwa], [heisei]])
    #expect(days.map(\.key.year) == [1, 1])
    #expect(days.map(\.key.month) == [5, 5])
    #expect(days.map(\.key.day) == [1, 1])
  }

  /// In 2020 the Chinese calendar had a leap fourth month after the fourth.
  /// The first day of each is a different day, the leap month's the later.
  @Test
  func `the first of a Chinese month and the first of its leap month are two days, the leap one later`() throws {
    var chinese = Calendar(identifier: .chinese)
    chinese.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
    let fourth = Self.entry(1, at: 1_587_616_200, in: "Asia/Shanghai") // 2020-04-23 12:30 CST
    let leap = Self.entry(2, at: 1_590_208_200, in: "Asia/Shanghai") // 2020-05-23 12:30 CST

    let days = JournalDay.group([fourth, leap], calendar: chinese)

    #expect(days.map(\.entries) == [[leap], [fourth]])
    #expect(days.map(\.key.month) == [4, 4])
    #expect(days.map(\.key.day) == [1, 1])
    #expect(days.map(\.key.isLeapMonth) == [true, false])
    #expect(days[1].key < days[0].key)
  }
}
