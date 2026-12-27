import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
import WidgetKit
@testable import Widgets

/// The card-of-the-day widget's timeline (FR-SYS-4): the invitation before
/// today's card is drawn and the card after, changing when the card's day
/// ends (FR-DAY-2, docs/adr/0032). The calendar, every date and the journal
/// are fixed (QE-7).
struct CardOfTheDayTimelineTests {
  // MARK: Internal

  @Test
  func `the widget's kind is the fixed name its timeline is reloaded by`() {
    #expect(CardOfTheDayTimeline.kind == "CardOfTheDay")
  }

  @Test
  func `before the draw the widget invites, and asks again at the next local midnight`() throws {
    let now = try Zones.date("2026-12-15T15:30:00-05:00")
    // Yesterday's card, and an ordinary draw today: neither is today's card.
    let yesterday = try Self.card(drawn: "2026-12-14T23:59:00-05:00")
    let ordinary = try Self.card(drawn: "2026-12-15T09:00:00-05:00", kind: .ordinary)
    let widget = try Self.widget(StubJournal([yesterday, ordinary]))
    #expect(widget.entry(at: now) == CardOfTheDayEntry(date: now, content: .invitation))
    let timeline = widget.timeline(at: now)
    #expect(timeline.entries == [CardOfTheDayEntry(date: now, content: .invitation)])
    #expect(try timeline.policy == .after(Zones.date("2026-12-16T00:00:00-05:00")))
  }

  @Test
  func `after the draw the widget shows the card, and at midnight the invitation, without a reload`() throws {
    let now = try Zones.date("2026-12-22T15:30:00-05:00")
    let midnight = try Zones.date("2026-12-23T00:00:00-05:00")
    let entry = try Self.card(drawn: "2026-12-22T09:00:00-05:00", orientation: .reversed, note: "Mine alone.")
    let widget = try Self.widget(StubJournal([entry]))
    let timeline = widget.timeline(at: now)
    #expect(timeline.entries.map(\.date) == [now, midnight])
    #expect(timeline.entries.last?.content == .invitation)
    #expect(timeline.policy == .after(midnight))
    #expect(timeline.entries.first == widget.entry(at: now))
    guard case let .card(card) = timeline.entries.first?.content else {
      Issue.record("today's card should show")
      return
    }

    #expect(card.entryID == entry.id)
    #expect(card.name == "The Moon")
    #expect(card.orientation == .reversed)
    #expect(card.deckName == "Fixture Deck")
    #expect(card.moonPhase == .waxingGibbous)
    #expect(!String(reflecting: timeline.entries).contains("Mine alone."), "a note never reaches the widget")
  }

  /// The card's day is 23 hours long when clocks go forward and 25 when they
  /// go back, in New York on 8 March and 1 November 2026.
  @Test(arguments: [
    ("2026-03-08T00:30:00-05:00", "2026-03-09T00:00:00-04:00"),
    ("2026-03-08T23:30:00-04:00", "2026-03-09T00:00:00-04:00"),
    ("2026-11-01T00:10:00-04:00", "2026-11-02T00:00:00-05:00"),
    ("2026-11-01T23:50:00-05:00", "2026-11-02T00:00:00-05:00"),
    ("2026-12-15T00:00:00-05:00", "2026-12-16T00:00:00-05:00"),
    ("2026-12-31T23:59:59-05:00", "2027-01-01T00:00:00-05:00"),
  ])
  func `drawn or not, the widget changes at the next local midnight, however long today is`(
    now: String,
    midnight: String,
  ) throws {
    let start = try Zones.date(now)
    let end = try Zones.date(midnight)
    #expect(try Self.widget(StubJournal()).timeline(at: start).policy == .after(end))
    let drawn = try Self.widget(StubJournal([Self.card(drawn: now)])).timeline(at: start)
    #expect(drawn.entries.map(\.date) == [start, end])
    #expect(drawn.entries.last?.content == .invitation)
    #expect(drawn.policy == .after(end))
  }

  /// FR-DAY-2: drawn at 21:00 in New York, the card is still today's in
  /// Paris at 05:30, and until New York's midnight. In Los Angeles it is
  /// today's until midnight there.
  @Test(arguments: [
    (Zones.paris, "2026-12-25T05:30:00+01:00", "2026-12-25T06:00:00+01:00"),
    (Zones.losAngeles, "2026-12-24T22:00:00-08:00", "2026-12-25T00:00:00-08:00"),
  ])
  func `after a flight the card stays until its day has ended in both places`(
    zone: String,
    now: String,
    end: String,
  ) throws {
    let journal = try StubJournal([Self.card(drawn: "2026-12-24T21:00:00-05:00")])
    let timeline = try Self.widget(journal, in: zone).timeline(at: Zones.date(now))
    #expect(Self.showsCard(timeline.entries.first))
    #expect(try timeline.entries.last == CardOfTheDayEntry(date: Zones.date(end), content: .invitation))
    #expect(try timeline.policy == .after(Zones.date(end)))
  }

  /// The clock ran a day ahead, a card was drawn, and the clock was set
  /// back: that card is not today's, and is its own day's when it comes.
  @Test
  func `a card dated tomorrow is not shown today, and is tomorrow`() throws {
    let journal = try StubJournal([Self.card(drawn: "2026-12-25T09:00:00-05:00")])
    let widget = try Self.widget(journal)
    #expect(try widget.entry(at: Zones.date("2026-12-24T12:00:00-05:00")).content == .invitation)
    #expect(try Self.showsCard(widget.entry(at: Zones.date("2026-12-25T00:00:00-05:00"))))
  }

  /// The card deleted, and drawn: each reload reads the journal afresh.
  @Test
  func `each reload shows what the journal holds now`() throws {
    let now = try Zones.date("2026-12-24T12:00:00-05:00")
    let journal = StubJournal()
    let widget = try Self.widget(journal)
    #expect(widget.timeline(at: now).entries.first?.content == .invitation)
    try journal.hold([Self.card(drawn: "2026-12-24T11:00:00-05:00")])
    #expect(Self.showsCard(widget.timeline(at: now).entries.first))
    journal.hold([])
    #expect(widget.timeline(at: now).entries.first?.content == .invitation)
    #expect(journal.reads == Array(repeating: DailyCardPeriod.draws(near: now), count: 3))
  }

  /// Whether today has a card is not known, so the widget neither shows one
  /// nor invites, and it asks again soon rather than at midnight.
  @Test(arguments: [JournalError.unopenable, .unavailable, .unreadable])
  func `a journal that cannot be read claims nothing, and is asked again in half an hour`(
    failure: JournalError,
  ) throws {
    let now = try Zones.date("2026-12-24T12:00:00-05:00")
    let widget = try Self.widget(StubJournal(failure: failure))
    let unknown = CardOfTheDayEntry(date: now, content: .unknown)
    #expect(widget.entry(at: now) == unknown)
    let timeline = widget.timeline(at: now)
    #expect(timeline.entries == [unknown])
    #expect(try timeline.policy == .after(Zones.date("2026-12-24T12:30:00-05:00")))
    #expect(widget.invitingMornings(from: now).isEmpty)
    #expect(CardOfTheDayTimeline.placeholder(at: now) == unknown)
  }

  /// The extension's own path, over files: no journal yet is no card, and a
  /// file that is not a journal is not known.
  @Test
  func `the widget reads the shared journal through the read-only reader`() async throws {
    let now = try Zones.date("2026-12-24T12:00:00-05:00")
    let directory = FileManager.default
      .temporaryDirectory
      .appending(path: "ChronoTarotKit.WidgetsTests.\(UUID().uuidString)", directoryHint: .isDirectory)
    let widget = try CardOfTheDayTimeline(
      calendar: Zones.calendar(in: Zones.newYork),
      dailyCards: JournalReader(directory: directory).dailyCards,
    )
    #expect(widget.entry(at: now).content == .invitation)
    let store = try SwiftDataJournalStore.onDisk(in: directory)
    defer {
      #expect(throws: Never.self) { try FileManager.default.removeItem(at: directory) }
    }
    try await store.append(Self.card(drawn: "2026-12-24T11:00:00-05:00"))
    #expect(Self.showsCard(widget.entry(at: now)))
    try await store.deleteAll()
    #expect(widget.entry(at: now).content == .invitation)
  }

  // MARK: Private

  private static func widget(
    _ journal: StubJournal,
    in zone: String = Zones.newYork,
  ) throws -> CardOfTheDayTimeline {
    try CardOfTheDayTimeline(calendar: Zones.calendar(in: zone), dailyCards: journal.dailyCards)
  }

  /// The Moon, drawn in New York at `text`.
  private static func card(
    drawn text: String,
    kind: JournalEntry.Kind = .daily,
    orientation: Orientation = .upright,
    note: String? = nil,
  ) throws -> JournalEntry {
    try .fixture(
      orientation: orientation,
      cardTitle: "The Moon",
      drawnAt: Zones.date(text),
      timeZoneID: Zones.newYork,
      kind: kind,
      note: note,
    )
  }

  private static func showsCard(_ entry: CardOfTheDayEntry?) -> Bool {
    if case .card = entry?.content {
      true
    } else {
      false
    }
  }
}
