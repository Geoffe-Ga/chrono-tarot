import Foundation
import Testing
import TestSupport
@testable import DecksFeature

/// The Settings screen's words come from DecksFeature's own String Catalog
/// (NFR-7, docs/adr/0019), and the catalog holds exactly the lines it uses.
struct SettingsCopyTests {
  // MARK: Internal

  @Test
  func `the catalog holds exactly the lines Settings uses, each explained for translators`() throws {
    let catalog = try Self.catalog()
    #expect(catalog.sourceLanguage == "en")
    #expect(Set(catalog.english.keys) == Set(SettingsCopy.allCases.map(\.rawValue)))
    for line in SettingsCopy.allCases {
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
    if SettingsCopy.bundle.url(forResource: "Localizable", withExtension: "strings") != nil {
      let english = try Self.catalog().english
      for line in SettingsCopy.allCases {
        let resolved = SettingsCopy.bundle.localizedString(forKey: line.rawValue, value: nil, table: nil)
        #expect(resolved == english[line.rawValue], "\(line.rawValue) should resolve from the compiled catalog")
      }
    } else {
      let shipped = try #require(
        SettingsCopy.bundle.url(forResource: "Localizable", withExtension: "xcstrings"),
        "DecksFeature's bundle holds neither the compiled catalog nor the catalog",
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

  /// DecksFeature's catalog as written in the repository.
  private static let catalogURL = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/DecksFeature/Localizable.xcstrings")

  /// The English wording, as drafted in the SPEC 6.6 voice for the owner.
  private static let drafted: [SettingsCopy: String] = [
    .title: "Settings",
    .reversals: "Reversals",
    .reversalsHint: "Cards can come up upside down, with their reversed meanings",
    .quickReveal: "Quick Reveal",
    .quickRevealHint: "Shows the card at once, without turning it over",
    .decksTitle: "Decks",
    .deckNotOwned: "Not owned",
    .deckHint: "Draw and Reference will use this deck",
    .decksFailed: "The decks could not be loaded. Open Settings again to retry.",
    .deckPreviewHint: "Shows its preview cards and price",
    .buy: "Buy for %@",
    .buyWithoutPrice: "Buy",
    .buying: "Buying…",
    .buyFailed: "The deck was not bought. Try again.",
    .buyOffline: "Buying a deck needs an internet connection. Connect, then try again.",
    .buyUnverified: "The App Store could not confirm this purchase. Close the app, then open it to check again.",
    .waitingForApproval: "Waiting for approval",
    .priceFinding: "Checking the price…",
    .priceUnavailable: "The price could not be loaded. Check your connection, then open this deck again.",
    .deckOwned: "You own this deck",
    .useDeck: "Use This Deck",
    .deckInUse: "Draw and Reference use this deck",
    .restore: "Restore Purchases",
    .restoring: "Restoring…",
    .restoreDone: "Your purchases are restored",
    .restoreNothing: "No purchases were found for this Apple Account",
    .restoreOffline: "Restoring purchases needs an internet connection. Connect, then try again.",
    .restoreFailed: "Purchases were not restored. Check your connection and your Apple Account, then try again.",
    .restoreUnverified: "The App Store could not confirm a purchase. Close the app, then open it to check again.",
    .aboutTitle: "About",
    .aboutVersion: "Version %@",
    .aboutPurpose: """
    ChronoTarot is for reflection and entertainment. The meanings are traditional associations, not \
    predictions or advice.
    """,
    .aboutShuffle: "Every draw is a fresh shuffle of the whole deck, so the same card can come up twice in a row.",
    .aboutPrivacyTitle: "Privacy",
    .aboutPrivacy: """
    ChronoTarot collects no data about you and makes no network requests of its own. Purchases go \
    through Apple's App Store. Your journal and settings are kept on this watch, and ChronoTarot does \
    not upload or sync them.
    """,
    .aboutArtTitle: "Deck Art",
    .aboutArtFailed: "The credits could not be loaded. Open About again to retry.",
  ]

  /// What DecksFeature's catalog holds.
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
