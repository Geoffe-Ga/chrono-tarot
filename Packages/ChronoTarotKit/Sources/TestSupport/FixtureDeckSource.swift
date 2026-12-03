public import DeckLibrary
import Foundation
public import TarotCore

/// A deck source over packs in memory, usually the shared fixture packs
/// (docs/SPEC.md 9.3: "fixture packs" in tests).
public struct FixtureDeckSource: DeckSource {
  // MARK: Lifecycle

  /// A source that serves `packs`, in that order.
  public init(packs: [DeckPack]) {
    self.contents = packs
  }

  // MARK: Public

  /// A source over the named fixture packs, each layered on the fixture base text.
  public static func fixtures(_ names: String...) throws(DeckLibraryError) -> Self {
    var packs: [DeckPack] = []
    for name in names {
      try packs.append(pack(name))
    }
    return Self(packs: packs)
  }

  /// The fixture pack in `Fixtures/decks/<name>/`, with the fixture base text.
  ///
  /// A fixture that breaks a rule other than the image rule holds only its
  /// `deck.json`, so it borrows the valid pack's file listing, as TarotCore's
  /// tests and the deck tool's tests list it. It then breaks its own rule
  /// alone.
  public static func pack(_ name: String) throws(DeckLibraryError) -> DeckPack {
    try pack(name, baseText: Repository.fixtures.appending(path: "base-text/base-text.json"))
  }

  /// A free fixture pack, resolved through a ``DeckLibrary``.
  public static func deck(_ name: String) async throws(DeckLibraryError) -> ResolvedDeck {
    try await DeckLibrary(source: Self(packs: [pack(name)])).defaultDeck()
  }

  /// The packs, in order.
  public func packs() -> [DeckPack] {
    contents
  }

  // MARK: Internal

  /// The fixture pack named `name`, layered on the base text at `baseTextURL`.
  static func pack(_ name: String, baseText baseTextURL: URL) throws(DeckLibraryError) -> DeckPack {
    let decks = Repository.fixtures.appending(path: "decks", directoryHint: .isDirectory)
    let baseText: Data
    do {
      baseText = try Data(contentsOf: baseTextURL)
    } catch {
      throw .unreadable(baseTextURL)
    }
    let own = try DeckPack(contentsOf: decks.appending(path: name, directoryHint: .isDirectory), baseText: baseText)
    guard own.files == ["deck.json"] else {
      return own
    }

    let valid = try DeckPack(
      contentsOf: decks.appending(path: validPack, directoryHint: .isDirectory),
      baseText: baseText,
    )
    return DeckPack(directory: own.directory, manifest: own.manifest, baseText: baseText, files: valid.files)
  }

  // MARK: Private

  private static let validPack = "fixture-deck"

  private let contents: [DeckPack]
}
