import Foundation
import TestSupport
@testable import TarotCore

/// The themes of every pack in the repository, the development decks and the
/// decks that ship, so a rule about colours is held to each.
enum RepositoryThemes {
  /// Each pack's theme, by the path of its manifest.
  static func all() throws -> [String: DeckTheme] {
    let manifests = try [Repository.developmentDecks, Repository.root.appending(path: "Decks")].flatMap { decks in
      try FileManager.default
        .contentsOfDirectory(at: decks, includingPropertiesForKeys: nil)
        .map { $0.appending(path: "deck.json") }
        .filter { FileManager.default.fileExists(atPath: $0.path) }
    }
    let themes = try manifests.map { file in
      try (file.path, JSONDecoder().decode(ManifestDocument.self, from: Data(contentsOf: file)).manifest.theme)
    }
    return Dictionary(uniqueKeysWithValues: themes)
  }
}
