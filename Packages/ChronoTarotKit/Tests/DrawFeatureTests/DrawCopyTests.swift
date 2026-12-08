import Foundation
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

  /// Xcode compiles the catalog into the module's bundle, so on the watch
  /// legs each line must resolve to its English. The SwiftPM command line
  /// that runs the host tests copies the catalog in uncompiled, so there the
  /// bundle must hold the catalog itself, unchanged. Either way the module
  /// ships its words, and nothing else.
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
  func `the card's label fills its name, orientation and deck in order`() {
    let label = DrawCopy.cardLabel.formatted("The Fool", "Upright", "Fixture Deck")
    let format = DrawCopy.cardLabel.string
    // The host's bundle holds the catalog uncompiled, so there the format is
    // the key itself and has nothing to fill.
    #expect(format == DrawCopy.cardLabel.rawValue || label == "The Fool, Upright, Fixture Deck")
  }

  @Test
  func `each announcement reads its own line`() {
    #expect(DrawAnnouncement.notSaved.copy == .notSavedAnnouncement)
    #expect(DrawAnnouncement.retryFailed.copy == .retryFailedAnnouncement)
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
    .prompt: "Tap Draw for a card",
    .drawButton: "Draw",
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
    .swipeHint: "Swipe up to draw again",
    .infoButton: "Card detail",
    .upright: "Upright",
    .reversed: "Reversed",
    .detailDone: "Done",
    .addNote: "Add Note",
    .addNoteHint: "Notes arrive in a later version",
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
