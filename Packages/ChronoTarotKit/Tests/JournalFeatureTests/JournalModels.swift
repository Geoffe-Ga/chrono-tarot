import DeckLibrary
import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// Journal models and entries for the Journal area's tests: a fixed calendar
/// in London, and decks from the shared fixture packs (QE-7).
@MainActor
enum JournalModels {
  /// A gregorian calendar in London: the watch's zone in these tests.
  static func london() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
    return calendar
  }

  /// The fixture packs' library.
  static func library() throws -> DeckLibrary {
    try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
  }

  /// A model that lists `store`, with the fixture decks and a London
  /// calendar.
  static func model(_ store: any JournalStore) throws -> JournalModel {
    try JournalModel(store: store, decks: library(), calendar: london())
  }

  /// `count` entries, one a minute, the newest last, numbered from 1.
  static func entries(_ count: Int, deckID: String = "fixture-deck") -> [JournalEntry] {
    (1 ... count).map { number in
      JournalEntry.fixture(
        id: SequentialIDs.id(UInt64(number)),
        position: CardPosition.allCases[number % CardPosition.allCases.count],
        cardTitle: "Card \(number)",
        drawnAt: Date(timeIntervalSince1970: 1_800_000_000 + Double(number) * 60),
        deckID: deckID,
      )
    }
  }

  /// A journal in memory holding `entries`.
  static func store(holding entries: [JournalEntry]) async throws -> InMemoryJournalStore {
    let store = InMemoryJournalStore()
    for entry in entries {
      try await store.append(entry)
    }
    return store
  }

  /// A gated journal holding `entries`.
  static func gated(holding entries: [JournalEntry]) async -> GatedReadJournalStore {
    let store = GatedReadJournalStore()
    for entry in entries {
      await store.append(entry)
    }
    return store
  }

  /// `entries`, newest first, as the Journal lists them.
  static func newestFirst(_ entries: [JournalEntry]) -> [JournalEntry] {
    entries.sorted { $1.precedes($0) }
  }

  /// The draw numbered `number` of those newer than every entry of
  /// ``entries(_:deckID:)``.
  static func newer(_ number: Int) -> JournalEntry {
    JournalEntry.fixture(
      id: SequentialIDs.id(UInt64(1000 + number)),
      drawnAt: Date(timeIntervalSince1970: 1_900_000_000 + Double(number) * 60),
    )
  }

  /// Loads the first `count` pages of `model`, as a wearer scrolling down
  /// does.
  static func loadPages(_ count: Int, of model: JournalModel) async throws {
    await model.load()
    for _ in 1 ..< count {
      await model.loadMore()
    }
    try #require(model.entries.count > (count - 1) * JournalModel.pageSize)
  }

  /// Loads the pages of `model` not loaded yet, as a wearer scrolling to the
  /// end does.
  static func loadRemainingPages(of model: JournalModel) async throws {
    try await waitUntil("the last page is loaded") {
      if model.hasMore {
        await model.loadMore()
      }
      return !model.hasMore
    }
  }
}
