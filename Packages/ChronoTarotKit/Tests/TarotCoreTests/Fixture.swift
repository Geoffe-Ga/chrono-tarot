import Foundation
import TarotCore
import Testing

/// Reads the files under `Fixtures/`, which the test target copies as a resource.
///
/// The deck tool (docs/SPEC.md 8.4) validates the same fixture packs, so a
/// rule's fixture lives on disk rather than in a test's source.
enum Fixture {
  /// The contents of a fixture file, by its path under `Fixtures/`.
  static func data(_ path: String) throws -> Data {
    try Data(contentsOf: url(path))
  }

  /// The regular files under a fixture directory, as paths relative to it:
  /// the listing a deck pack is validated against.
  static func files(in path: String) throws -> Set<String> {
    let root = try url(path).path
    let manager = FileManager.default
    let entries = try #require(manager.enumerator(atPath: root)).compactMap { $0 as? String }
    return Set(entries.filter { entry in
      var isDirectory: ObjCBool = false
      return manager.fileExists(atPath: "\(root)/\(entry)", isDirectory: &isDirectory) && !isDirectory.boolValue
    })
  }

  /// The files of a fixture pack, by its directory under `Fixtures/decks/`.
  ///
  /// A fixture that breaks a rule other than the image rule holds only its
  /// `deck.json`, so it borrows the valid pack's images. The deck tool's
  /// tests list a pack the same way (`scripts/deck_tool/tests`).
  static func packFiles(_ deck: String) throws -> Set<String> {
    let own = try files(in: "decks/\(deck)")
    return own == ["deck.json"] ? try files(in: "decks/fixture-deck") : own
  }

  /// A fixture pack, by its directory under `Fixtures/decks/`, layered over
  /// the fixture base text and validated.
  static func deck(_ deck: String) throws -> ResolvedDeck {
    try ResolvedDeck(
      manifest: DeckManifest.decode(from: data("decks/\(deck)/deck.json")),
      base: BaseText.decode(from: data("base-text/base-text.json")),
      files: packFiles(deck),
    )
  }

  /// The location of a fixture file or directory, by its path under `Fixtures/`.
  static func url(_ path: String) throws -> URL {
    let resources = try #require(Bundle.module.resourceURL)
    return resources.appendingPathComponent("Fixtures").appendingPathComponent(path)
  }
}
