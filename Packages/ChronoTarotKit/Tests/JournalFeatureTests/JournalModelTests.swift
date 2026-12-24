import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

@MainActor
struct JournalModelTests {
  // MARK: Internal

  @Test
  func `the list is empty before it loads`() throws {
    let model = try JournalModels.model(InMemoryJournalStore())
    #expect(model.entries.isEmpty)
    #expect(model.days.isEmpty)
    #expect(!model.loadFailed)
  }

  @Test
  func `loading lists the saved draws newest first`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    try await store.append(Self.fool)
    try await store.append(Self.magician)
    let model = try JournalModels.model(store)
    await model.load()
    #expect(model.entries == [Self.magician, Self.fool])
    #expect(!model.loadFailed)
  }

  /// FR-JRN-1: the loaded entries are grouped by the day each was drawn,
  /// in its own zone, through the injected calendar.
  @Test
  func `the loaded entries are grouped by day through the injected calendar`() async throws {
    let tokyo = JournalEntry.fixture(
      id: SequentialIDs.id(3),
      drawnAt: Date(timeIntervalSince1970: 1_797_089_400),
      timeZoneID: "Asia/Tokyo",
    )
    let store = try await JournalModels.store(holding: [Self.fool, tokyo])
    let model = try JournalModels.model(store)
    await model.load()
    #expect(try model.days == JournalDay.group(model.entries, calendar: JournalModels.london()))
    #expect(model.days.map(\.key) == [
      JournalDay.Key(era: 1, year: 2027, month: 1, isLeapMonth: false, day: 15),
      JournalDay.Key(era: 1, year: 2026, month: 12, isLeapMonth: false, day: 13),
    ])
  }

  @Test
  func `loading again shows a draw saved after the first load`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    let model = try JournalModels.model(store)
    await model.load()
    #expect(model.entries.isEmpty)
    try await store.append(Self.fool)
    await model.load()
    #expect(model.entries == [Self.fool])
  }

  @Test
  func `a journal that cannot be read is reported`() async throws {
    let model = try JournalModels.model(FailingJournalStore())
    await model.load()
    #expect(model.loadFailed)
    #expect(model.entries.isEmpty)
  }

  @Test
  func `a journal that could not be read and then can be clears the failure`() async throws {
    let store = RecoveringJournalStore(failures: 1)
    let model = try JournalModels.model(store)
    await model.load()
    #expect(model.loadFailed)
    try await store.append(Self.fool)
    await model.load()
    #expect(!model.loadFailed, "a successful load should clear the earlier failure")
    #expect(model.entries == [Self.fool])
  }

  @Test(.timeLimit(.minutes(1)))
  func `a load that a newer load overtook does not overwrite the newer list`() async throws {
    let store = GatedReadJournalStore()
    let model = try JournalModels.model(store)
    await store.holdNextRead(answering: [])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await store.append(Self.fool)
      await model.load()
      #expect(model.entries == [Self.fool])
      await store.release()
    }
    #expect(model.entries == [Self.fool], "an older load that answers late must not overwrite a newer one")
    #expect(!model.loadFailed)
  }

  @Test(.timeLimit(.minutes(1)))
  func `a load whose task was cancelled changes nothing`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: [])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      // As SwiftUI cancels the Journal's load task when its key changes.
      group.cancelAll()
      await store.release()
    }
    #expect(model.entries == [Self.fool], "a cancelled load must not replace the list")
  }

  /// A row's time is the time of the draw in the zone it was drawn in, in
  /// the locale's short style (NFR-7), whatever zone the watch is in now.
  @Test
  func `a row's time is the draw's time in its own zone, formatted for the locale`() throws {
    let model = try JournalModels.model(InMemoryJournalStore())
    let tokyo = JournalEntry.fixture(drawnAt: Date(timeIntervalSince1970: 1_797_089_400), timeZoneID: "Asia/Tokyo")
    let london = JournalEntry.fixture(drawnAt: tokyo.drawnAt, timeZoneID: "Europe/London")
    let tokyoTime = model.time(of: tokyo, locale: Locale(identifier: "en_US"))
    let londonTime = model.time(of: london, locale: Locale(identifier: "en_US"))
    // The locale's style puts a narrow no-break space before AM and PM.
    #expect(tokyoTime.replacing("\u{202F}", with: " ") == "12:30 AM")
    #expect(londonTime.replacing("\u{202F}", with: " ") == "3:30 PM")
  }

  @Test
  func `a day's title is read through the model's calendar`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: [Self.fool]))
    await model.load()
    let day = try #require(model.days.first)
    #expect(try model.title(of: day, locale: Locale(identifier: "en_US")) == day.title(
      locale: Locale(identifier: "en_US"),
      calendar: JournalModels.london(),
    ))
    #expect(model.title(of: day, locale: Locale(identifier: "en_US")) == "Jan 15, 2027")
  }

  // MARK: Private

  private static let fool = JournalEntry.fixture(
    id: SequentialIDs.id(1),
    position: CardPosition.allCases[0],
    cardTitle: "The Fool",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
  )
  private static let magician = JournalEntry.fixture(
    id: SequentialIDs.id(2),
    position: CardPosition.allCases[1],
    cardTitle: "The Magician",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_060),
  )
}
