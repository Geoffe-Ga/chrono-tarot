import Foundation
import Testing
@testable import DrawFeature

/// Draw's words come from DrawFeature's own String Catalog (NFR-7,
/// docs/adr/0019), and the catalog holds exactly the lines Draw uses.
struct DrawCopyTests {
  // MARK: Internal

  @Test(arguments: DrawCopy.allCases)
  func `each line of Draw's copy is in DrawFeature's String Catalog`(line: DrawCopy) {
    let found = DrawCopy.bundle.localizedString(forKey: line.rawValue, value: Self.missing, table: nil)
    #expect(found != Self.missing, "\(line.rawValue) is missing from DrawFeature's Localizable.xcstrings")
  }

  @Test
  func `the catalog holds no line Draw does not use`() throws {
    let url = try #require(
      DrawCopy.bundle.url(forResource: "Localizable", withExtension: "strings"),
      "the String Catalog should compile into DrawFeature's bundle",
    )
    let compiled = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
    let table = try #require(compiled as? [String: String])
    #expect(Set(table.keys) == Set(DrawCopy.allCases.map(\.rawValue)))
  }

  @Test
  func `the English copy is the wording drafted for the owner's review`() {
    let english = Dictionary(uniqueKeysWithValues: DrawCopy.allCases.map { ($0, $0.string) })
    #expect(english == Self.drafted)
  }

  @Test
  func `each announcement reads its own line`() {
    #expect(DrawAnnouncement.notSaved.copy == .notSavedAnnouncement)
    #expect(DrawAnnouncement.retryFailed.copy == .retryFailedAnnouncement)
  }

  // MARK: Private

  /// What a lookup returns for a key the catalog lacks: no real line is this.
  private static let missing = "\u{0}missing"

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
  ]
}
