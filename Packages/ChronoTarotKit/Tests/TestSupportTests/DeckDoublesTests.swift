import DeckLibrary
import Foundation
import TarotCore
import Testing
@testable import TestSupport

// MARK: - DeckDoublesTests

/// The deck sources the test targets share (docs/adr/0012).
struct DeckDoublesTests {
  @Test
  func `a fixture pack carries its manifest, the fixture base text, and its files`() throws {
    let pack = try FixtureDeckSource.pack("fixture-deck")
    let fixtures = Repository.fixtures
    #expect(pack.directory.lastPathComponent == "fixture-deck")
    #expect(try pack.manifest == Data(contentsOf: fixtures.appending(path: "decks/fixture-deck/deck.json")))
    #expect(try pack.baseText == Data(contentsOf: fixtures.appending(path: "base-text/base-text.json")))
    #expect(pack.files.count == 78 * 2 + 1)
    #expect(pack.files.contains("cards/major.00.heic"))
  }

  @Test
  func `a fixture that holds only a manifest borrows the valid pack's images`() throws {
    let pack = try FixtureDeckSource.pack("invalid-blank-title")
    #expect(pack.directory.lastPathComponent == "invalid-blank-title")
    #expect(try pack.files == FixtureDeckSource.pack("fixture-deck").files)
  }

  @Test
  func `an unknown fixture is unreadable`() {
    let missing = Repository.fixtures.appending(path: "decks/no-such-deck/deck.json")
    #expect(throws: DeckLibraryError.unreadable(missing)) {
      try FixtureDeckSource.pack("no-such-deck")
    }
  }

  @Test
  func `a fixture pack whose base text is missing is unreadable`() {
    let missing = Repository.fixtures.appending(path: "base-text/no-such-base-text.json")
    #expect(throws: DeckLibraryError.unreadable(missing)) {
      try FixtureDeckSource.pack("fixture-deck", baseText: missing)
    }
  }

  @Test
  func `a fixture source serves its packs in order`() throws {
    let source = try FixtureDeckSource.fixtures("plain-deck", "fixture-deck")
    let packs = source.packs()
    #expect(packs.map(\.directory.lastPathComponent) == ["plain-deck", "fixture-deck"])
  }

  @Test
  func `a fixture deck resolves through the library`() async throws {
    let deck = try await FixtureDeckSource.deck("fixture-deck")
    #expect(deck.manifest.name == "Fixture Deck")
    #expect(deck.cards.count == 78)
  }

  @Test
  func `the counting source counts every read and passes packs through`() async throws {
    let inner = try FixtureDeckSource.fixtures("fixture-deck")
    let source = CountingDeckSource(wrapping: inner)
    #expect(await source.loads == 0)
    let first = try await source.packs()
    let second = try await source.packs()
    #expect(first == second)
    #expect(first == inner.packs())
    #expect(await source.loads == 2)
  }

  @Test
  func `the counting source counts a read that fails, and passes the error through`() async {
    let missing = FileManager.default.temporaryDirectory.appending(path: "no-such-decks-\(UUID().uuidString)")
    let source = CountingDeckSource(wrapping: BundleDeckSource(roots: [missing]))
    await #expect(throws: DeckLibraryError.sourceUnavailable(missing)) {
      try await source.packs()
    }
    #expect(await source.loads == 1)
  }

  @Test
  func `the repository paths point at the fixtures and the development decks`() {
    let manager = FileManager.default
    #expect(manager.fileExists(atPath: Repository.fixtures.appending(path: "expectations.json").path))
    #expect(manager.fileExists(atPath: Repository.developmentDecks.appending(path: "base-text.json").path))
  }
}
