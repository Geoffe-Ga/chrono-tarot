public import Foundation

/// Reads deck packs from directories on disk, such as the `Decks` folder in
/// the app bundle (docs/SPEC.md 10.3).
///
/// Each root holds a `base-text.json` and one directory per pack. The roots
/// are given to it: it never looks up a bundle itself, so the composition root
/// decides which directories the app reads (ARCH-5).
public struct BundleDeckSource: DeckSource {
  // MARK: Lifecycle

  /// A source over `roots`, read in the order given.
  public init(roots: [URL]) {
    self.roots = roots
  }

  // MARK: Public

  /// Every pack under every root: root by root, and within a root in the
  /// order of the packs' directory names. Hidden directories are skipped, and
  /// so are plain files beside the base text.
  ///
  /// - Throws: ``DeckLibraryError/sourceUnavailable(_:)`` for a root that
  ///   cannot be listed, and ``DeckLibraryError/unreadable(_:)`` for a base
  ///   text or a `deck.json` that cannot be read.
  public func packs() throws(DeckLibraryError) -> [DeckPack] {
    var packs: [DeckPack] = []
    for root in roots {
      try packs += Self.packs(in: root)
    }
    return packs
  }

  // MARK: Private

  private static let baseTextName = "base-text.json"

  private let roots: [URL]

  private static func packs(in root: URL) throws(DeckLibraryError) -> [DeckPack] {
    let names: [String]
    do {
      names = try FileManager.default.contentsOfDirectory(atPath: root.path)
    } catch {
      throw .sourceUnavailable(root)
    }
    let baseTextURL = root.appending(path: baseTextName)
    let baseText: Data
    do {
      baseText = try Data(contentsOf: baseTextURL)
    } catch {
      throw .unreadable(baseTextURL)
    }
    var packs: [DeckPack] = []
    // Built from `root` as given, so every URL the source reports starts with it.
    let directories = names.sorted().filter { !$0.hasPrefix(".") }.map { name in
      root.appending(path: name, directoryHint: .isDirectory)
    }
    for directory in directories where isDirectory(directory) {
      try packs.append(DeckPack(contentsOf: directory, baseText: baseText))
    }
    return packs
  }

  private static func isDirectory(_ url: URL) -> Bool {
    var isDirectory: ObjCBool = false
    return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
  }
}
