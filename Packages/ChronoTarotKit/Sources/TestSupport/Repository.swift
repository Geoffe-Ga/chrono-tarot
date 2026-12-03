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
}
