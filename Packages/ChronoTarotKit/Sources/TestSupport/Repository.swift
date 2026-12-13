public import Foundation

/// Directories of the repository the tests read, found from this file's path.
///
/// A test target cannot read another target's resources, so the deck fixtures
/// TarotCore's tests copy as a resource are reached by path instead. The
/// Linux container mounts the repository at its own path, so the paths hold
/// there too.
public enum Repository {
  /// The repository's top directory.
  public static let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // TestSupport
    .deletingLastPathComponent() // Sources
    .deletingLastPathComponent() // ChronoTarotKit
    .deletingLastPathComponent() // Packages
    .deletingLastPathComponent()

  /// The shared deck fixtures: `decks/<pack>/` and `base-text/base-text.json`
  /// (docs/SPEC.md 8.4).
  public static var fixtures: URL {
    root.appending(path: "Packages/ChronoTarotKit/Tests/TarotCoreTests/Fixtures", directoryHint: .isDirectory)
  }

  /// The development pack's root, which Debug builds of the app bundle
  /// (docs/adr/0016).
  public static var developmentDecks: URL {
    root.appending(path: "DevelopmentDecks", directoryHint: .isDirectory)
  }

  /// The lines of the source file at `path` under the repository's top
  /// directory, each trimmed of the spaces around it. A test that pins a
  /// line of wiring no behaviour can reach then matches the whole line
  /// however it is indented, and never a fragment of a longer line.
  public static func sourceLines(_ path: String) throws -> [String] {
    let source = try String(contentsOf: root.appending(path: path), encoding: .utf8)
    return source.split(separator: "\n", omittingEmptySubsequences: false).map { line in
      line.trimmingCharacters(in: .whitespaces)
    }
  }
}
