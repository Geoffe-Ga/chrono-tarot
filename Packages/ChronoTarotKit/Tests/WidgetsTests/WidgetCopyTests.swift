import Foundation
import TarotCore
import Testing
import TestSupport
@testable import Widgets

/// The widget's words come from the Widgets module's own String Catalog
/// (NFR-7, docs/adr/0019), and the catalog holds exactly the lines it uses.
struct WidgetCopyTests {
  // MARK: Internal

  /// The English wording, as drafted in the SPEC 6.6 voice for the owner.
  static let drafted: [WidgetCopy: String] = [
    .title: "Card of the day",
    .invitation: "Draw today's card",
    .draw: "Draw",
    .unknown: "Open ChronoTarot to check",
    .stamped: "%1$@ · %2$@",
    .stampedReversed: "%1$@, %2$@ · %3$@",
    .cardLabel: "%1$@, %2$@, %3$@, card of the day, %4$@",
    .upright: "Upright",
    .reversed: "Reversed",
    .newMoon: "New Moon",
    .waxingCrescent: "Waxing Crescent",
    .firstQuarter: "First Quarter",
    .waxingGibbous: "Waxing Gibbous",
    .fullMoon: "Full Moon",
    .waningGibbous: "Waning Gibbous",
    .lastQuarter: "Last Quarter",
    .waningCrescent: "Waning Crescent",
    .name: "Card of the Day",
    .summary: "Shows today's card, or invites you to draw it.",
    .drawControlName: "Draw a card",
    .drawControlSummary: "Opens ChronoTarot and draws a card.",
    .drawControlTarget: "Area",
    .drawControlTargetDraw: "Draw",
  ]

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

  /// Where the build compiled the catalog into the module's bundle, each line
  /// must resolve to its English: on the watch legs, and on the Mac host with
  /// Xcode 27.2, which CI uses. Xcode 26.3's SwiftPM copies the catalog in
  /// uncompiled, so there the bundle must hold the catalog itself, unchanged.
  /// Either way the module ships its words, and nothing else.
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

  /// Draw says the same things in the same words (#54), so the two never
  /// disagree about today's card.
  @Test
  func `the widget's words for today's card are Draw's`() throws {
    let draw = try Self.catalog(of: "DrawFeature").english
    let pairs: [(WidgetCopy, String)] = [
      (.title, "daily.unknown"), (.invitation, "daily.invitation"), (.cardLabel, "daily.card.label"),
      (.upright, "orientation.upright"), (.reversed, "orientation.reversed"),
    ] + MoonPhase.allCases.map { (.moonPhase($0), "moonPhase.\($0.rawValue)") }
    for (line, key) in pairs {
      #expect(Self.drafted[line] == draw["draw.\(key)"], "\(line.rawValue)")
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
  private static let catalogURL = catalogURL(of: "Widgets")

  private static func catalogURL(of module: String) -> URL {
    Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/\(module)/Localizable.xcstrings")
  }

  /// What the catalog of `module` holds.
  private static func catalog(of module: String = "Widgets") throws -> CatalogLines {
    let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalogURL(of: module)))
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
