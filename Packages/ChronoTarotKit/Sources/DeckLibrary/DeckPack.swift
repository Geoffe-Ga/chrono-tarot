public import Foundation

/// One deck pack as a source hands it over: its files, read but not yet
/// decoded or checked (docs/SPEC.md 8.3).
public struct DeckPack: Hashable, Sendable {
  // MARK: Lifecycle

  /// A pack from parts already in hand.
  ///
  /// - Parameters:
  ///   - directory: the pack's directory, where its images are.
  ///   - manifest: the bytes of its `deck.json`.
  ///   - baseText: the bytes of the `base-text.json` it inherits.
  ///   - files: its regular files, as paths relative to `directory`.
  public init(directory: URL, manifest: Data, baseText: Data, files: Set<String>) {
    self.directory = directory
    self.manifest = manifest
    self.baseText = baseText
    self.files = files
  }

  /// Reads the pack in `directory`: its `deck.json` and the listing of its files.
  ///
  /// - Throws: ``DeckLibraryError/unreadable(_:)`` naming the `deck.json`
  ///   that cannot be read.
  public init(contentsOf directory: URL, baseText: Data) throws(DeckLibraryError) {
    let manifestURL = directory.appending(path: Self.manifestName)
    do {
      self.manifest = try Data(contentsOf: manifestURL)
    } catch {
      throw .unreadable(manifestURL)
    }
    self.directory = directory
    self.baseText = baseText
    self.files = Self.files(in: directory)
  }

  // MARK: Public

  /// The pack's directory, where its images are.
  public let directory: URL

  /// The bytes of its `deck.json`.
  public let manifest: Data

  /// The bytes of the `base-text.json` it inherits.
  public let baseText: Data

  /// Its regular files, as paths relative to ``directory``, such as
  /// `deck.json` and `cards/major.00.heic`. Hidden files count, so a stray
  /// one is reported as an orphan, as the deck tool reports it.
  public let files: Set<String>

  // MARK: Private

  private static let manifestName = "deck.json"

  private static func files(in directory: URL) -> Set<String> {
    let manager = FileManager.default
    let root = directory.path
    let entries = manager.enumerator(atPath: root)?.compactMap { $0 as? String } ?? []
    return Set(entries.filter { entry in
      var isDirectory: ObjCBool = false
      return manager.fileExists(atPath: "\(root)/\(entry)", isDirectory: &isDirectory) && !isDirectory.boolValue
    })
  }
}
