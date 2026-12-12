import Foundation
import TarotCore
import Testing
@testable import Journal

/// What every ``JournalStore`` promises, run against each store the app and
/// the tests use, so the two never disagree.
struct JournalStoreContractTests {
  /// The stores the contract is checked against.
  enum Kind: CaseIterable {
    case inMemory
    case swiftData

    // MARK: Internal

    /// A new, empty store of this kind.
    func make() throws -> any JournalStore {
      switch self {
      case .inMemory: InMemoryJournalStore()
      case .swiftData: try SwiftDataJournalStore.inMemory()
      }
    }
  }

  /// A journal never loses an entry silently: a second entry with an id
  /// already saved is refused, and the first stays exactly as it was.
  @Test(arguments: Kind.allCases)
  func `an entry with an id already saved is refused, and the saved entry is kept`(kind: Kind) async throws {
    let store = try kind.make()
    let first = Entries.entry(1, note: "The first.")
    let second = Entries.entry(1, position: CardPosition.allCases[3], orientation: .reversed, note: "Not this.")
    try await store.append(first)
    await #expect(throws: JournalError.duplicate) {
      try await store.append(second)
    }
    #expect(try await store.entries() == [first])
  }

  @Test(arguments: Kind.allCases)
  func `entries with different ids are all kept, oldest first`(kind: Kind) async throws {
    let store = try kind.make()
    let late = Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 60))
    let early = Entries.entry(2, drawnAt: Date(timeIntervalSince1970: 0))
    try await store.append(late)
    try await store.append(early)
    #expect(try await store.entries() == [early, late])
  }
}
