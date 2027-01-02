import Foundation
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// Draw's words come from DrawFeature's own String Catalog (NFR-7,
/// docs/adr/0019), and the catalog holds exactly the lines Draw uses.
struct DrawCopyTests {
  // MARK: Internal

  @Test
  func `the catalog holds exactly the lines Draw uses, each explained for translators`() throws {
    let catalog = try Self.catalog()
    #expect(catalog.sourceLanguage == "en")
    #expect(Set(catalog.english.keys) == Set(DrawCopy.allCases.map(\.rawValue)))
    for line in DrawCopy.allCases {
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
    if DrawCopy.bundle.url(forResource: "Localizable", withExtension: "strings") != nil {
      let english = try Self.catalog().english
      for line in DrawCopy.allCases {
        #expect(line.string == english[line.rawValue], "\(line.rawValue) should resolve from the compiled catalog")
      }
    } else {
      let shipped = try #require(
        DrawCopy.bundle.url(forResource: "Localizable", withExtension: "xcstrings"),
        "DrawFeature's bundle holds neither the compiled catalog nor the catalog",
      )
      #expect(try Data(contentsOf: shipped) == source)
    }
  }

  @Test
  func `each announcement reads its own line`() {
    #expect(DrawAnnouncement.notSaved.copy == .notSavedAnnouncement)
    #expect(DrawAnnouncement.retryFailed.copy == .retryFailedAnnouncement)
    #expect(DrawAnnouncement.dailyUnreadable.copy == .dailyUnreadable)
  }

  /// Each phase's key is made from its raw value, which is not translated.
  @Test(arguments: MoonPhase.allCases)
  func `each moon phase has its own line, keyed by its raw value`(phase: MoonPhase) {
    #expect(DrawCopy.moonPhase(phase).rawValue == "draw.moonPhase.\(phase.rawValue)")
  }

  // MARK: Private

  /// A catalog's source language, and each key's comment and English.
  private struct CatalogLines {
    let sourceLanguage: String?
    let comments: [String: String]
    let english: [String: String]
  }

  /// DrawFeature's catalog as written in the repository.
  private static let catalogURL = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/DrawFeature/Localizable.xcstrings")

  /// The English wording, as drafted in the SPEC 6.6 voice for the owner.
  private static let drafted: [DrawCopy: String] = [
    .artUnavailable: "Card art unavailable",
    .dailyInvitation: "Draw today's card",
    .dailyDrawn: "Today's card",
    .dailyUnknown: "Card of the day",
    .dailyWord: "Today",
    .dailyUnreadable: "The card of the day needs your journal, which couldn't be read",
    .dailyCardLabel: "%1$@, %2$@, %3$@, card of the day, %4$@",
    .newMoon: "New Moon",
    .waxingCrescent: "Waxing Crescent",
    .firstQuarter: "First Quarter",
    .waxingGibbous: "Waxing Gibbous",
    .fullMoon: "Full Moon",
    .waningGibbous: "Waning Gibbous",
    .lastQuarter: "Last Quarter",
    .waningCrescent: "Waning Crescent",
    .drawButton: "Draw a card",
    .notSaved: "Not saved to the journal",
    .notSavedAnnouncement: "Card drawn, but not saved to the journal",
    .deckFailedTitle: "Deck unavailable",
    .deckFailedMessage: "This deck could not be opened. Try again.",
    .retryButton: "Try Again",
    .retryingButton: "Trying Again…",
    .retryHint: "Opens the deck again",
    .retryFailedAnnouncement: "The deck still could not be opened",
    .cardLabel: "%1$@, %2$@, %3$@",
    .cardHintSkip: "Shows the card now",
    .cardHintDetail: "Opens card detail",
    .backToDraw: "Back to Draw",
    .scrollHint: "Scroll",
    .enlargeArt: "Enlarge Card",
    .infoButton: "Card detail",
    .upright: "Upright",
    .reversed: "Reversed",
    .detailDone: "Done",
    .settingsButton: "Settings",
    .addNote: "Add Note",
    .editNote: "Edit Note",
    .noteHeading: "Note",
    .addNoteHint: "This card wasn't saved, so it can't take a note",
  ]

  /// What DrawFeature's catalog holds.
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
