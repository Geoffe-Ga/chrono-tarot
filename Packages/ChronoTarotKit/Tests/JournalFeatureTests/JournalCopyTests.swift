import Foundation
import Testing
import TestSupport
@testable import JournalFeature

/// The Journal area's words come from JournalFeature's own String Catalog
/// (NFR-7, docs/adr/0019), and the catalog holds exactly the lines it uses.
struct JournalCopyTests {
  // MARK: Internal

  @Test
  func `the catalog holds exactly the lines the Journal uses, each explained for translators`() throws {
    let catalog = try Self.catalog()
    #expect(catalog.sourceLanguage == "en")
    #expect(Set(catalog.english.keys) == Set(JournalCopy.allCases.map(\.rawValue)))
    for line in JournalCopy.allCases {
      #expect(!(catalog.comments[line.rawValue] ?? "").isEmpty, "\(line.rawValue) needs a comment for translators")
    }
  }

  @Test
  func `the catalog's English is the wording drafted for the owner's review`() throws {
    let english = try Self.catalog().english
    #expect(english == Dictionary(uniqueKeysWithValues: Self.drafted.map { ($0.key.rawValue, $0.value) }))
  }

  /// Xcode compiles the catalog into the module's bundle, so on the watch
  /// legs each line must resolve to its English. The SwiftPM command line
  /// that runs the host tests copies the catalog in uncompiled, so there the
  /// bundle must hold the catalog itself, unchanged. Either way the module
  /// ships its words, and nothing else.
  @Test
  func `the module's bundle carries the catalog, compiled or as written`() throws {
    let source = try Data(contentsOf: Self.catalogURL)
    if JournalCopy.bundle.url(forResource: "Localizable", withExtension: "strings") != nil {
      let english = try Self.catalog().english
      for line in JournalCopy.allCases {
        #expect(line.string == english[line.rawValue], "\(line.rawValue) should resolve from the compiled catalog")
      }
    } else {
      let shipped = try #require(
        JournalCopy.bundle.url(forResource: "Localizable", withExtension: "xcstrings"),
        "JournalFeature's bundle holds neither the compiled catalog nor the catalog",
      )
      #expect(try Data(contentsOf: shipped) == source)
    }
  }

  // MARK: Private

  /// A catalog's source language, and each key's comment and English.
  private struct CatalogLines {
    let sourceLanguage: String?
    let comments: [String: String]
    let english: [String: String]
  }

  /// JournalFeature's catalog as written in the repository.
  private static let catalogURL = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/JournalFeature/Localizable.xcstrings")

  /// The English wording. The orientations match Draw's, so a card reads
  /// the same way in both areas (owner ruling 3 on #29).
  private static let drafted: [JournalCopy: String] = [
    .artUnavailable: "Card art unavailable",
    .meaningHeading: "Meaning when drawn",
    .noteHeading: "Note",
    .loadFailed: "The journal could not be opened",
    .pageFailed: "Older draws could not be loaded",
    .empty: "Draw a card and it appears here",
    .entryLabel: "%1$@, %2$@, %3$@",
    .upright: "Upright",
    .reversed: "Reversed",
  ]

  /// What JournalFeature's catalog holds.
  private static func catalog() throws -> CatalogLines {
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalogURL))
    let root = try #require(json as? [String: Any])
    let strings = try #require(root["strings"] as? [String: [String: Any]])
    let comments = strings.compactMapValues { $0["comment"] as? String }
    let english = strings.compactMapValues { entry -> String? in
      let localizations = entry["localizations"] as? [String: [String: [String: String]]]
      return localizations?["en"]?["stringUnit"]?["value"]
    }
    return CatalogLines(sourceLanguage: root["sourceLanguage"] as? String, comments: comments, english: english)
  }
}
