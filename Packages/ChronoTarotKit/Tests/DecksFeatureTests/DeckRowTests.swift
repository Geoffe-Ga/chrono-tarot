import DeckLibrary
import DesignSystem
import SwiftUI
import Testing
import TestSupport
@testable import DecksFeature

/// A deck's row holds its layout on the narrowest watch and at the largest
/// text (A11Y-2). On the Mac the accessibility size is drawn at the default
/// one, so that case is real on the watch simulator legs (`Rendered`).
@MainActor
struct DeckRowTests {
  // MARK: Internal

  @Test(arguments: [DynamicTypeSize.large, .accessibility5])
  func `a long name wraps within the narrowest row and is never cut off`(size: DynamicTypeSize) throws {
    for deck in [Self.deck(isOwned: true, isActive: true), Self.deck(isOwned: false, isActive: false)] {
      let row = Self.row(deck).dynamicTypeSize(size)
      let narrow = try #require(Rendered.size(of: row, width: Self.narrowest))
      let wide = try #require(Rendered.size(of: row, width: 2000))
      #expect(narrow.width <= Self.narrowest, "\(narrow.width) wide")
      #expect(narrow.height > wide.height, "the name takes more lines: \(narrow.height), \(wide.height)")
      // Offered too little height, it still takes all its lines.
      let squeezed = try #require(Rendered.size(of: row, width: Self.narrowest, height: 10))
      #expect(squeezed.height == narrow.height)
    }
  }

  @Test
  func `only a deck that is not owned carries the line that says so`() throws {
    let owned = try #require(Rendered.size(of: Self.row(Self.deck(isOwned: true, isActive: false)), width: 2000))
    let locked = try #require(Rendered.size(of: Self.row(Self.deck(isOwned: false, isActive: false)), width: 2000))
    #expect(locked.height >= owned.height + Spacing.small, "\(locked.height), \(owned.height)")
  }

  @Test
  func `the active deck's row draws a mark at its trailing edge, and another owned deck's does not`() throws {
    let width = 300.0
    let marked = try #require(
      Rendered.drawnBox(of: Self.row(Self.deck(isOwned: true, isActive: true, name: "Deck")), width: width, height: 60),
    )
    let plain = try #require(
      Rendered.drawnBox(
        of: Self.row(Self.deck(isOwned: true, isActive: false, name: "Deck")),
        width: width,
        height: 60,
      ),
    )
    #expect(marked.width > plain.width + width / 4, "\(marked), \(plain)")
  }

  @Test
  func `the decks' part of Settings lays out loading, read and failed`() async {
    let library = ScriptedDeckChoosing()
    let model = DecksModel(library: library)
    _ = DecksSection(model: model).body
    await model.load()
    _ = DecksSection(model: model).body
    await library.setFailing(true)
    await model.load()
    _ = DecksSection(model: model).body
    #expect(model.status == .failed)
  }

  // MARK: Private

  /// The width a 40 mm watch, 162 pt across, leaves a list row's content
  /// once the list and the row have taken their margins, rounded down.
  private static let narrowest = 130.0

  private static func row(_ deck: CatalogDeck) -> some View {
    DeckRow(deck: deck) {
      // A layout test chooses nothing.
    } open: {
      // And opens nothing.
    }
    .buttonStyle(.plain)
  }

  private static func deck(
    isOwned: Bool,
    isActive: Bool,
    name: String = "Tarot de Marseille by Nicolas Conver (1760)",
  ) -> CatalogDeck {
    CatalogDeck(id: "deck", name: name, isOwned: isOwned, isActive: isActive, isChosen: isActive)
  }
}
