import Foundation
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

// MARK: - BundleDeckSourceTests

/// The source the app reads decks through: directories that each hold a
/// `base-text.json` and one directory per pack (docs/SPEC.md 8.3, 10.3).
struct BundleDeckSourceTests {
  // MARK: Internal

  @Test
  func `the development pack the app bundles in Debug loads and passes every rule`() async throws {
    let library = DeckLibrary(source: BundleDeckSource(roots: [Repository.developmentDecks]))
    let deck = try await library.defaultDeck()
    #expect(deck.manifest.id == "development")
    #expect(deck.cards.count == 78)
    let image = try await library.imageURL(.card, at: CardPosition.allCases[77], inDeck: "development")
    #expect(FileManager.default.fileExists(atPath: image.path))
  }

  @Test
  func `packs come root by root, each root's packs in name order, hidden directories skipped`() throws {
    let first = try Self.makeRoot(packs: ["b-pack", "a-pack", ".a-pack.build-1"])
    let second = try Self.makeRoot(packs: ["0-pack"])
    defer { Self.remove(first, second) }
    let packs = try BundleDeckSource(roots: [first, second]).packs()
    #expect(packs.map(\.directory.lastPathComponent) == ["a-pack", "b-pack", "0-pack"])
  }

  @Test
  func `a pack carries its manifest, its root's base text, and every file below it`() throws {
    let root = try Self.makeRoot(packs: ["a-pack"])
    defer { Self.remove(root) }
    let pack = try #require(BundleDeckSource(roots: [root]).packs().first)
    #expect(pack.manifest == Data(#"{"id":"a-pack"}"#.utf8))
    #expect(pack.baseText == Data(Self.baseText.utf8))
    #expect(pack.files == ["deck.json", "cards/major.00.heic", "thumbs/.hidden"])
  }

  @Test
  func `a root that does not exist makes the source unavailable`() {
    let missing = FileManager.default.temporaryDirectory.appending(path: "no-such-decks-\(UUID().uuidString)")
    #expect(throws: DeckLibraryError.sourceUnavailable(missing)) {
      try BundleDeckSource(roots: [missing]).packs()
    }
  }

  @Test
  func `a root without base text is unreadable`() throws {
    let root = try Self.makeRoot(packs: ["a-pack"], baseText: false)
    defer { Self.remove(root) }
    #expect(throws: DeckLibraryError.unreadable(root.appending(path: "base-text.json"))) {
      try BundleDeckSource(roots: [root]).packs()
    }
  }

  @Test
  func `a pack directory without a manifest is unreadable`() throws {
    let root = try Self.makeRoot(packs: [])
    defer { Self.remove(root) }
    let stray = root.appending(path: "stray", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: stray, withIntermediateDirectories: true)
    #expect(throws: DeckLibraryError.unreadable(stray.appending(path: "deck.json"))) {
      try BundleDeckSource(roots: [root]).packs()
    }
  }

  @Test
  func `no roots means no packs`() throws {
    #expect(try BundleDeckSource(roots: []).packs().isEmpty)
  }

  // MARK: Private

  private static let baseText = #"{"schemaVersion":1,"cards":{}}"#

  /// A temporary root: base text, a stray file, and the named packs, each
  /// with a manifest, one card image and a hidden thumbnail file.
  private static func makeRoot(packs: [String], baseText: Bool = true) throws -> URL {
    let manager = FileManager.default
    let root = manager.temporaryDirectory.appending(path: "decks-\(UUID().uuidString)", directoryHint: .isDirectory)
    try manager.createDirectory(at: root, withIntermediateDirectories: true)
    if baseText {
      try Data(Self.baseText.utf8).write(to: root.appending(path: "base-text.json"))
    }
    try Data("not a pack".utf8).write(to: root.appending(path: "README"))
    for pack in packs {
      let directory = root.appending(path: pack, directoryHint: .isDirectory)
      try manager.createDirectory(at: directory.appending(path: "cards"), withIntermediateDirectories: true)
      try manager.createDirectory(at: directory.appending(path: "thumbs"), withIntermediateDirectories: true)
      try Data(#"{"id":"\#(pack)"}"#.utf8).write(to: directory.appending(path: "deck.json"))
      try Data().write(to: directory.appending(path: "cards/major.00.heic"))
      try Data().write(to: directory.appending(path: "thumbs/.hidden"))
    }
    return root
  }

  private static func remove(_ roots: URL...) {
    for root in roots {
      do {
        try FileManager.default.removeItem(at: root)
      } catch {
        Issue.record("could not remove \(root.path): \(error)")
      }
    }
  }
}
