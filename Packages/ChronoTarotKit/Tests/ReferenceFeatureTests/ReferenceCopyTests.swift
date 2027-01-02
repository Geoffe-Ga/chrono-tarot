import Foundation
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// Reference's words come from ReferenceFeature's own String Catalog (NFR-7,
/// docs/adr/0019), and the catalog holds exactly the lines Reference uses.
struct ReferenceCopyTests {
  // MARK: Internal

  @Test
  func `the catalog holds exactly the lines Reference uses, each explained for translators`() throws {
    let catalog = try Self.catalog()
    #expect(catalog.sourceLanguage == "en")
    #expect(Set(catalog.english.keys) == Set(ReferenceCopy.allCases.map(\.rawValue)))
    for line in ReferenceCopy.allCases {
      #expect(!(catalog.comments[line.rawValue] ?? "").isEmpty, "\(line.rawValue) needs a comment for translators")
    }
  }

  @Test
  func `the catalog's English is the wording drafted for the owner's review`() throws {
    let english = try Self.catalog().english
    #expect(english == Dictionary(uniqueKeysWithValues: Self.drafted.map { ($0.key.rawValue, $0.value) }))
  }

  @Test
  func `the counts are plurals, one card or many`() throws {
    #expect(try Self.catalog().plurals == [
      ReferenceCopy.groupCount.rawValue: ["one": "%lld card", "other": "%lld cards"],
      ReferenceCopy.previewCount.rawValue: ["one": "%lld preview card", "other": "%lld preview cards"],
    ])
  }

  /// Where the build compiled the catalog into the module's bundle, each line
  /// must resolve to its English, and each count to its plural: on the watch
  /// legs, and on the Mac host with Xcode 27.2, which CI uses. Xcode 26.3's
  /// SwiftPM copies the catalog in uncompiled, so there the bundle must hold
  /// the catalog itself, unchanged.
  @Test
  func `the module's bundle carries the catalog, compiled or as written`() throws {
    let source = try Data(contentsOf: Self.catalogURL)
    if ReferenceCopy.bundle.url(forResource: "Localizable", withExtension: "strings") != nil {
      for line in ReferenceCopy.allCases where ![.groupCount, .previewCount].contains(line) {
        #expect(line.string == Self.drafted[line], "\(line.rawValue) should resolve from the compiled catalog")
      }
      #expect(ReferenceGroup(group: .major, name: "Majors", count: 1).countLine == "1 card")
      #expect(ReferenceGroup(group: .cups, name: "Cups", count: 14).countLine == "14 cards")
      #expect(ReferenceLockedDeck(id: "marseille", name: "Marseille", count: 1).countLine == "1 preview card")
      #expect(ReferenceLockedDeck(id: "marseille", name: "Marseille", count: 4).countLine == "4 preview cards")
    } else {
      let shipped = try #require(
        ReferenceCopy.bundle.url(forResource: "Localizable", withExtension: "xcstrings"),
        "ReferenceFeature's bundle holds neither the compiled catalog nor the catalog",
      )
      #expect(try Data(contentsOf: shipped) == source)
    }
  }

  @Test
  func `a group's count line is laid out by the plural's format`() {
    let group = ReferenceGroup(group: .cups, name: "Coupes", count: 14)
    #expect(group.countLine(format: "%lld cards") == "14 cards")
    #expect(group.identifier == "reference.group.cups")
    #expect(group.id == .cups)
  }

  // MARK: Private

  /// A catalog's source language, and each key's comment, English, and
  /// plural forms.
  private struct CatalogLines {
    let sourceLanguage: String?
    let comments: [String: String]
    let english: [String: String]
    let plurals: [String: [String: String]]
  }

  /// ReferenceFeature's catalog as written in the repository.
  private static let catalogURL = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/ReferenceFeature/Localizable.xcstrings")

  /// The English wording, as drafted in the SPEC 6.6 voice for the owner.
  /// A plural's English is its "other" form.
  private static let drafted: [ReferenceCopy: String] = [
    .title: "Reference",
    .groupCount: "%lld cards",
    .loading: "Loading the deck…",
    .failedTitle: "Couldn't open the deck",
    .failedMessage: "The deck's cards couldn't be read. Try again.",
    .retry: "Retry",
    .retryHint: "Reads the deck again.",
    .upright: "Upright",
    .reversed: "Reversed",
    .flip: "Flip",
    .flipHint: "Turns the card the other way up.",
    .enlargeArt: "Enlarge Card",
    .cardLabel: "%1$@, %2$@",
    .searchPrompt: "Search cards",
    .noResults: "No cards match",
    .searchResultLabel: "%1$@, %2$@",
    .recentsHeader: "Recent",
    .lockedHeader: "Decks You Don't Own",
    .previewCount: "%lld preview cards",
  ]

  /// What ReferenceFeature's catalog holds.
  private static func catalog() throws -> CatalogLines {
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalogURL))
    let root = try #require(json as? [String: Any])
    let strings = try #require(root["strings"] as? [String: [String: Any]])
    let comments = strings.compactMapValues { $0["comment"] as? String }
    let plurals = strings
      .mapValues { entry in
        let localizations = entry["localizations"] as? [String: [String: Any]]
        let variations = localizations?["en"]?["variations"] as? [String: [String: [String: [String: String]]]]
        return (variations?["plural"] ?? [:]).compactMapValues { $0["stringUnit"]?["value"] }
      }
      .filter { !$0.value.isEmpty }
    let english = strings.compactMapValues { entry -> String? in
      let localizations = entry["localizations"] as? [String: [String: Any]]
      let unit = localizations?["en"]?["stringUnit"] as? [String: String]
      return unit?["value"]
    }
    .merging(plurals.compactMapValues { $0["other"] }) { single, _ in single }
    return CatalogLines(
      sourceLanguage: root["sourceLanguage"] as? String,
      comments: comments,
      english: english,
      plurals: plurals,
    )
  }
}
