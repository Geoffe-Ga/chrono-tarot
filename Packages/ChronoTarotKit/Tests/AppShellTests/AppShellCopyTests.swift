import Foundation
import Testing
import TestSupport
@testable import AppShell

/// The words of the intents and the lost deck's notice come from AppShell's own String Catalog
/// (NFR-7, docs/adr/0019), and the catalog holds exactly the lines it uses.
struct AppShellCopyTests {
  // MARK: Internal

  @Test
  func `the catalog holds exactly the lines AppShell uses, each explained for translators`() throws {
    let catalog = try Self.catalog()
    #expect(catalog.sourceLanguage == "en")
    #expect(Set(catalog.english.keys) == Set(AppShellCopy.allCases.map(\.rawValue)))
    for line in AppShellCopy.allCases {
      #expect(!(catalog.comments[line.rawValue] ?? "").isEmpty, "\(line.rawValue) needs a comment for translators")
    }
  }

  @Test
  func `the catalog's English is the wording drafted for the owner's review`() throws {
    let english = try Self.catalog().english
    #expect(english == Dictionary(uniqueKeysWithValues: Self.drafted.map { ($0.key.rawValue, $0.value) }))
  }

  /// Where the build compiled the catalog into the module's bundle, each line
  /// must resolve to its English: on the watch legs, and on the Mac host with
  /// Xcode 27.2, which CI uses. Xcode 26.3's SwiftPM copies the catalog in
  /// uncompiled, so there the bundle must hold the catalog itself, unchanged.
  /// Either way the module ships its words, and nothing else.
  @Test
  func `the module's bundle carries the catalog, compiled or as written`() throws {
    let source = try Data(contentsOf: Self.catalogURL)
    if AppShellCopy.bundle.url(forResource: "Localizable", withExtension: "strings") != nil {
      let english = try Self.catalog().english
      for line in AppShellCopy.allCases {
        let resolved = AppShellCopy.bundle.localizedString(forKey: line.rawValue, value: nil, table: nil)
        #expect(resolved == english[line.rawValue], "\(line.rawValue) should resolve from the compiled catalog")
      }
    } else {
      let shipped = try #require(
        AppShellCopy.bundle.url(forResource: "Localizable", withExtension: "xcstrings"),
        "AppShell's bundle holds neither the compiled catalog nor the catalog",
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

  /// AppShell's catalog as written in the repository.
  private static let catalogURL = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/AppShell/Localizable.xcstrings")

  /// The English wording, as drafted in the SPEC 6.6 voice for the owner.
  private static let drafted: [AppShellCopy: String] = [
    .drawCardTitle: "Draw a card",
    .uprightSaved: "%1$@, upright. %2$@",
    .reversedSaved: "%1$@, reversed. %2$@",
    .uprightNotSaved: "%1$@, upright. Not saved to the journal. %2$@",
    .reversedNotSaved: "%1$@, reversed. Not saved to the journal. %2$@",
    .uprightUnopenable: """
    %1$@, upright. Not saved, because your journal couldn't be opened. It hasn't been changed. %2$@
    """,
    .reversedUnopenable: """
    %1$@, reversed. Not saved, because your journal couldn't be opened. It hasn't been changed. %2$@
    """,
    .deckFailed: "The deck could not be opened, so no card was drawn. Try again.",
    .lookUpCardTitle: "Look up a card",
    .whichCard: "Which card?",
    .lookedUp: "%1$@, upright. %2$@",
    .lookUpDeckFailed: "The deck could not be opened, so the card could not be looked up. Try again.",
    .noSuchCard: "That card is no longer in ChronoTarot. Choose another card.",
    .cardType: "Card",
    .cardsDeckFailed: "The deck could not be opened. Try again.",
    .lostDeckTitle: "Deck no longer available",
    .lostDeckMessage: """
    %1$@ is no longer available. Draw and Reference now use %2$@. If you bought it, use Restore Purchases in Settings.
    """,
    .lostDeckDone: "OK",
  ]

  /// What AppShell's catalog holds.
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
