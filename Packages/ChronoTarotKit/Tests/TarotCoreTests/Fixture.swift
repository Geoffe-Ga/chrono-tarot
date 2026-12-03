import Foundation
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

  /// The location of a fixture file or directory, by its path under `Fixtures/`.
  static func url(_ path: String) throws -> URL {
    let resources = try #require(Bundle.module.resourceURL)
    return resources.appendingPathComponent("Fixtures").appendingPathComponent(path)
  }
}
