import Foundation
import Testing
import TestSupport

/// Where the features put the deck's look on what the system would colour
/// badly by itself (docs/adr/0040). `swift test` runs on the Mac, which draws
/// none of these controls as the watch does, so the lines are pinned.
struct DeckLookSourceTests {
  // MARK: Internal

  /// The tint beats a destructive button's role, so each is pinned to red.
  /// The buttons are counted too, so a new one cannot be forgotten.
  @Test(arguments: [
    ("JournalFeature/JournalView", 2),
    ("JournalFeature/JournalDeleteAllFooter", 1),
    ("JournalFeature/JournalSelectionBar", 1),
    ("JournalFeature/JournalEntryDetailView", 1),
    ("JournalFeature/NoteEditorScreen", 1),
  ])
  func `every destructive button stays red`(file: String, count: Int) throws {
    let lines = try Self.source(file)
    #expect(lines.count { $0.contains("role: .destructive") } == count)
    #expect(lines.count { $0 == ".tint(Palette.destructive)" } == count)
  }

  @Test
  func `no other file has a destructive button`() throws {
    let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources")
    let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
    let buttons = try files.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }.reduce(0) { total, file in
      let lines = try Repository.lines(of: String(contentsOf: file, encoding: .utf8))
      return total + lines.count { $0.contains("role: .destructive") }
    }
    #expect(buttons == 6)
  }

  @Test
  func `the Journal's note editor wears the look, and its close button does not`() throws {
    let lines = try Self.source("JournalFeature/JournalView")
    let body = try #require(Repository.block(startingWith: "public var body", in: lines))
    let look = try #require(body.firstIndex(of: ".deckLook(look)"))
    let sheet = try #require(body
      .firstIndex(
        of: ".sheet(item: $model.noteEditor) { NoteEditorScreen(model: $0).deckLook(look).sheetGround(look) }",
      ))
    let clear = try #require(body.firstIndex(of: ".tint(nil)"))
    #expect(look < sheet && sheet < clear)
  }

  @Test
  func `the Settings list, a deck's page and About wear the look inside their navigation stack`() throws {
    let lines = try Self.source("DecksFeature/SettingsView")
    let stack = try #require(Repository.block(startingWith: "NavigationStack", in: lines))
    #expect(stack.contains(".deckLook(look)"))
    #expect(stack.contains { $0.hasSuffix("DeckPageView(model: decks).deckLook(look) }") })
    #expect(stack.contains { $0.hasSuffix("AboutView(model: about).deckLook(look) }") })
    #expect(lines.count { $0.contains(".deckLook(") } == 3, "none outside the stack")
  }

  /// On the tint: Buy, and Flip and Select in the toolbar. On the backdrop:
  /// every bordered button in a sheet, and Select All over the Journal's list,
  /// whose label would take the tint over whatever is blurred under it.
  @Test(arguments: [
    ("DecksFeature/DeckOfferView", ".deckLabel(on: .tint)", 1),
    ("ReferenceFeature/ReferenceCardDetailView", ".deckLabel(on: .tint)", 1),
    ("JournalFeature/JournalSelectButton", ".deckLabel(on: .tint)", 1),
    ("DecksFeature/DeckOfferView", ".deckLabel(on: .backdrop)", 1),
    ("DecksFeature/RestoreView", ".deckLabel(on: .backdrop)", 1),
    ("JournalFeature/NoteEditorScreen", ".deckLabel(on: .backdrop)", 2),
    ("JournalFeature/JournalSelectionBar", ".deckLabel(on: .backdrop)", 1),
  ])
  func `a label the tint would spoil has its own colour`(file: String, label: String, count: Int) throws {
    #expect(try Self.source(file).count { $0.contains(label) } == count)
  }

  // MARK: Private

  private static func source(_ file: String) throws -> [String] {
    try Repository.sourceLines("Packages/ChronoTarotKit/Sources/\(file).swift")
  }
}
