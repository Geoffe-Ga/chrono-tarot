import DesignSystem
import Foundation
import Testing
import TestSupport
@testable import DrawFeature
@testable import TarotCore

/// The deck's look on Draw and its sheets (DS-6, docs/adr/0040): made of the
/// derived colours, the active deck's at the draw control, and a shown
/// card's own.
@MainActor
struct DrawLookTests {
  // MARK: Internal

  @Test
  func `a look is made of the derived colours, not the theme's own`() {
    let sepia = DeckTheme(
      accent: ThemeColor(red: 0x5A, green: 0x3E, blue: 0x00),
      gradient: [ThemeColor(red: 0xF5, green: 0xE6, blue: 0xC8), ThemeColor(red: 0, green: 0, blue: 0)],
    )
    #expect(DeckLook(sepia) == DeckLook(
      tint: DeckTint(red: 0xA2, green: 0x92, blue: 0x6E),
      onTint: .dark,
      backdrop: [DeckTint(red: 0x49, green: 0x45, blue: 0x3C), DeckTint(red: 0, green: 0, blue: 0)],
      surface: DeckTint(red: 0x49, green: 0x45, blue: 0x3C),
    ))
  }

  /// A pack in the repository whose own colours could not carry text would
  /// not look as its manifest says. This names it.
  @Test
  func `the packs in the repository keep their own colours`() throws {
    let manifests = try [Repository.developmentDecks, Repository.root.appending(path: "Decks")].flatMap { decks in
      try FileManager.default
        .contentsOfDirectory(at: decks, includingPropertiesForKeys: nil)
        .map { $0.appending(path: "deck.json") }
        .filter { FileManager.default.fileExists(atPath: $0.path) }
    }
    #expect(manifests.count >= 2)
    for file in manifests {
      let theme = try JSONDecoder().decode(ManifestDocument.self, from: Data(contentsOf: file)).manifest.theme
      let colors = InterfaceColors(theme)
      #expect(colors.tint == theme.accent, "\(file.path)")
      #expect(colors.backdrop == theme.gradient, "\(file.path)")
    }
  }

  @Test
  func `there is no look until a deck is read, and a deck that fails has none`() async throws {
    let loading = try DrawModels.fixture()
    #expect(loading.interfaceLook == nil)
    #expect(DrawScreen(model: loading).look == nil)
    let failing = DrawModels.failing()
    await failing.loadDeck()
    #expect(failing.interfaceLook == nil)
  }

  @Test
  func `a card on show keeps its deck's look, while the interface wears the new deck's`() async throws {
    let service = try await SwitchingDrawService()
    let model = DrawModels.serving(service)
    await model.draw()
    let first = await DeckLook(service.theme(of: 0))
    let second = await DeckLook(service.theme(of: 1))
    #expect(first != second)
    await service.use(1)
    model.activeDeckChanged()
    await model.loadDeck()
    #expect(DrawScreen(model: model).look == first)
    #expect(model.interfaceLook == second)
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).look == second)
  }

  /// Each sheet is handed the look itself, and the presenter's tint is
  /// cleared outside the sheet, so the system's close button can be read.
  @Test
  func `the Draw area and each of its sheets wear the look, and the close buttons do not`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/DrawView.swift")
    let body = try #require(Repository.block(startingWith: "public var body", in: lines))
    let look = try #require(body.firstIndex(of: ".deckLook(screen.look)"))
    let sheet = try #require(body.firstIndex(of: ".sheet(item: $model.destination, content: detailSheet)"))
    let clear = try #require(body.firstIndex(of: ".tint(nil)"))
    #expect(look < sheet && sheet < clear)
    let sheets = try #require(Repository.block(startingWith: "func detailSheet(", in: lines))
    #expect(sheets.contains(".deckLook(model.shownLook)"))
    #expect(sheets.contains(".sheet(item: $model.noteEditor) { noteSheet(for: $0).deckLook(model.shownLook) }"))
    #expect(sheets.contains("settings().environment(\\.deckLook, model.shownLook)"))
  }

  /// The system's semantic colours have no fixed value, so nothing laid on
  /// the gradient wears them, and no button on it or in a sheet leaves its
  /// label to the tint.
  @Test
  func `words on the deck's colours wear the fixed tokens`() throws {
    for file in ["DrawView", "DrawWords", "DailyCardButton", "DeckFailedView", "NotSavedLine"] {
      let lines = try Self.source(file)
      #expect(!lines.contains { $0.contains("Palette.primaryText") || $0.contains("Palette.secondaryText") }, "\(file)")
    }
    #expect(try Self.source("DeckFailedView").contains { $0.contains(".deckLabel(on: .backdrop)") })
    #expect(try Self.source("CardDetailView").count { $0.contains(".deckLabel(on: .backdrop)") } == 2)
  }

  // MARK: Private

  private static func source(_ file: String) throws -> [String] {
    try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/\(file).swift")
  }
}
