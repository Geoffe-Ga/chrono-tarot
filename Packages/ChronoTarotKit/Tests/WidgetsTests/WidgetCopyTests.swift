import Foundation
import Testing
import TestSupport
@testable import Widgets

/// The widget's words come from the Widgets module's own String Catalog
/// (NFR-7, docs/adr/0019), and the catalog holds exactly the lines it uses.
struct WidgetCopyTests {
  // MARK: Internal

  @Test
  func `the catalog holds exactly the lines the widget uses, each explained for translators`() throws {
    let catalog = try Self.catalog()
    #expect(catalog.sourceLanguage == "en")
    #expect(Set(catalog.english.keys) == Set(WidgetCopy.allCases.map(\.rawValue)))
    for line in WidgetCopy.allCases {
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
    if WidgetCopy.bundle.url(forResource: "Localizable", withExtension: "strings") != nil {
      let english = try Self.catalog().english
      for line in WidgetCopy.allCases {
        let resolved = WidgetCopy.bundle.localizedString(forKey: line.rawValue, value: nil, table: nil)
        #expect(resolved == english[line.rawValue], "\(line.rawValue) should resolve from the compiled catalog")
      }
    } else {
      let shipped = try #require(
        WidgetCopy.bundle.url(forResource: "Localizable", withExtension: "xcstrings"),
        "the Widgets module's bundle holds neither the compiled catalog nor the catalog",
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

  /// The Widgets module's catalog as written in the repository.
  private static let catalogURL = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/Widgets/Localizable.xcstrings")

  /// The English wording, as drafted in the SPEC 6.6 voice for the owner.
  private static let drafted: [WidgetCopy: String] = [
    .title: "Card of the day",
    .invitation: "Tap to draw",
    .name: "Card of the Day",
    .summary: "Invites you to draw today's card.",
  ]

  /// What the Widgets module's catalog holds.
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
