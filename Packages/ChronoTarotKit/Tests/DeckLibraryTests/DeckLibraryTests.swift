import Foundation
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

// MARK: - DeckLibraryTests

/// The library over fixture packs (docs/SPEC.md 9.3): it reads the source
/// once, rejects a pack that breaks a rule, and serves decks and image files.
@Suite(.timeLimit(.minutes(5)))
struct DeckLibraryTests {
  // MARK: Internal

  static let premiumAccess = #"{ "kind": "premium", "productID": "com.example.deck" }"#

  /// A fixture pack with another identifier and access, for the cases no
  /// fixture on disk covers.
  static func variant(of name: String, id: String, access: String) throws -> DeckPack {
    let pack = try FixtureDeckSource.pack(name)
    let text = try #require(String(bytes: pack.manifest, encoding: .utf8))
      .replacing(#""id": "\#(name)""#, with: #""id": "\#(id)""#)
      .replacing(#"{ "kind": "free" }"#, with: access)
    return DeckPack(directory: pack.directory, manifest: Data(text.utf8), baseText: pack.baseText, files: pack.files)
  }

  @Test
  func `the library reads the source once however often it is asked`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let library = DeckLibrary(source: source)
    let first = try await library.defaultDeck()
    let second = try await library.deck(id: "fixture-deck")
    _ = try await library.imageURL(.card, at: Self.fool, inDeck: "fixture-deck")
    #expect(first == second)
    #expect(first.cards.count == 78)
    #expect(await source.loads == 1)
  }

  @Test
  func `concurrent callers share one read of the source`() async throws {
    let source = try GatedDeckSource(.success(FixtureDeckSource.fixtures("fixture-deck").packs()))
    let library = DeckLibrary(source: source)
    let outcomes = try await Self.whileLoading(library, from: source) {
      await Self.outcome(of: library, deck: "fixture-deck")
    }
    #expect(outcomes == [.success("fixture-deck"), .success("fixture-deck")])
    #expect(await source.calls == 1)
  }

  @Test
  func `a load that failed is tried again on the next request`() async {
    let missing = FileManager.default.temporaryDirectory.appending(path: "no-such-decks-\(UUID().uuidString)")
    let source = CountingDeckSource(wrapping: BundleDeckSource(roots: [missing]))
    let library = DeckLibrary(source: source)
    await #expect(throws: DeckLibraryError.sourceUnavailable(missing)) { try await library.defaultDeck() }
    await #expect(throws: DeckLibraryError.sourceUnavailable(missing)) { try await library.deck(id: "fixture-deck") }
    #expect(await source.loads == 2)
  }

  @Test
  func `concurrent callers of a load that fails all get its error`() async throws {
    let source = GatedDeckSource(.failure(.noFreeDeck))
    let library = DeckLibrary(source: source)
    let outcomes = try await Self.whileLoading(library, from: source) {
      await Self.outcome(of: library, deck: nil)
    }
    #expect(outcomes == [.failure(.noFreeDeck), .failure(.noFreeDeck)])
    #expect(await source.calls == 1)
  }

  @Test
  func `a caller cancelled during the load does not hand its cancellation to the callers waiting on it`() async throws {
    let source = try CancellableDeckSource(packs: FixtureDeckSource.fixtures("fixture-deck").packs())
    let library = DeckLibrary(source: source)
    let first = Call { await Self.outcome(of: library, deck: "fixture-deck") }
    try await waitUntil("the first request is inside the source") { await source.isHeld }
    let waiter = Call { await Self.outcome(of: library, deck: "fixture-deck") }
    try await waitUntil("the second request waits") { await library.waitingCount == 1 }
    first.cancel()
    _ = try await first.value("the cancelled request ends")
    await source.release()
    #expect(try await waiter.value("the waiter is answered") == .success("fixture-deck"))
    #expect(await source.calls == 2, "the waiter should take the load over in its own task")
  }

  @Test
  func `a source with no packs loads, and has no default deck`() async {
    let source = CountingDeckSource(wrapping: FixtureDeckSource(packs: []))
    let library = DeckLibrary(source: source)
    await #expect(throws: DeckLibraryError.noFreeDeck) { try await library.defaultDeck() }
    await #expect(throws: DeckLibraryError.noFreeDeck) { try await library.defaultDeck() }
    #expect(await source.loads == 1)
  }

  @Test
  func `the default deck is the first free deck, not the first deck`() async throws {
    let premium = try Self.variant(of: "fixture-deck", id: "premium-deck", access: Self.premiumAccess)
    let source = try FixtureDeckSource(packs: [
      premium,
      FixtureDeckSource.pack("fixture-deck"),
      FixtureDeckSource
        .pack("plain-deck"),
    ])
    let library = DeckLibrary(source: source)
    #expect(try await library.defaultDeck().manifest.id == "fixture-deck")
    #expect(try await library.deck(id: "premium-deck").manifest.access == .premium(productID: "com.example.deck"))
  }

  @Test
  func `a source with no free deck has no default deck`() async throws {
    let premium = try Self.variant(of: "fixture-deck", id: "premium-deck", access: Self.premiumAccess)
    let library = DeckLibrary(source: FixtureDeckSource(packs: [premium]))
    await #expect(throws: DeckLibraryError.noFreeDeck) { try await library.defaultDeck() }
  }

  @Test
  func `an unknown deck identifier is a typed error`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    await #expect(throws: DeckLibraryError.deckNotFound("waite-smith-1909")) {
      try await library.deck(id: "waite-smith-1909")
    }
    await #expect(throws: DeckLibraryError.deckNotFound("waite-smith-1909")) {
      try await library.imageURL(.thumbnail, at: Self.fool, inDeck: "waite-smith-1909")
    }
  }

  @Test
  func `a pack that breaks a rule fails the load and is named, never skipped`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck", "invalid-blank-title"))
    let error = await #expect(throws: DeckLibraryError.self) { try await library.defaultDeck() }
    guard case let .invalid(deck, validation) = error else {
      Issue.record("expected an invalid pack, got \(String(describing: error))")
      return
    }

    #expect(deck == "invalid-blank-title")
    #expect(validation.violations == [.blankTitle(CardPosition.allCases[1])])
  }

  @Test
  func `a manifest that does not decode fails the load and is named`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("invalid-unknown-key"))
    await #expect(throws: DeckLibraryError.malformed(deck: "invalid-unknown-key", .unknownKey("colour"))) {
      try await library.defaultDeck()
    }
  }

  @Test
  func `base text that does not decode fails the load and is named`() async throws {
    let pack = try FixtureDeckSource.pack("fixture-deck")
    let broken = DeckPack(
      directory: pack.directory,
      manifest: pack.manifest,
      baseText: Data("{}".utf8),
      files: pack
        .files,
    )
    let library = DeckLibrary(source: FixtureDeckSource(packs: [broken]))
    await #expect(throws: DeckLibraryError.malformedBaseText(deck: "fixture-deck", .missingField("schemaVersion"))) {
      try await library.defaultDeck()
    }
  }

  @Test
  func `two packs with one identifier fail the load`() async throws {
    let source = try FixtureDeckSource(packs: [
      FixtureDeckSource.pack("fixture-deck"),
      FixtureDeckSource
        .pack("fixture-deck"),
    ])
    let library = DeckLibrary(source: source)
    await #expect(throws: DeckLibraryError.duplicateDeck("fixture-deck")) { try await library.defaultDeck() }
  }

  @Test
  func `a card image and a thumbnail are files of the pack, by position`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    let card = try await library.imageURL(.card, at: Self.fool, inDeck: "fixture-deck")
    let thumbnail = try await library.imageURL(.thumbnail, at: Self.fool, inDeck: "fixture-deck")
    #expect(card.pathComponents.suffix(3) == ["fixture-deck", "cards", "major.00.heic"])
    #expect(thumbnail.pathComponents.suffix(3) == ["fixture-deck", "thumbs", "major.00.heic"])
    #expect(FileManager.default.fileExists(atPath: card.path))
    #expect(FileManager.default.fileExists(atPath: thumbnail.path))
  }

  // MARK: Private

  private static let fool = CardPosition.allCases[0]

  /// The outcome of asking `library` for the deck `id`, or for the default
  /// deck when `id` is `nil`: the deck identifier, or the error.
  private static func outcome(of library: DeckLibrary, deck id: String?) async -> Result<String, DeckLibraryError> {
    do {
      let deck =
        if let id {
          try await library.deck(id: id)
        } else {
          try await library.defaultDeck()
        }
      return .success(deck.manifest.id)
    } catch {
      return .failure(error)
    }
  }

  /// Makes `request` twice, the second time only once the first is inside
  /// the source and the second is waiting on the library, then lets the
  /// source answer. The order is forced, not left to the scheduler, so the
  /// second request always meets a load in progress.
  private static func whileLoading(
    _ library: DeckLibrary,
    from source: GatedDeckSource,
    request: @escaping @Sendable () async -> Result<String, DeckLibraryError>,
  ) async throws -> [Result<String, DeckLibraryError>] {
    let first = Call(request)
    try await waitUntil("the first request is inside the source") { await source.isHeld }
    let second = Call(request)
    // A library that does not share the load sends the second request to
    // the source instead; the wait ends then too, and the test fails on the
    // count.
    try await waitUntil("the second request waits, or is inside the source") {
      let waiting = await library.waitingCount
      let calls = await source.calls
      return waiting >= 1 || calls >= 2
    }
    await source.release()
    return try await [first.value("the first request is answered"), second.value("the second request is answered")]
  }
}
