import DeckLibrary
import DesignSystem
import DrawService
import Foundation
import TarotCore
import TestSupport
@testable import DrawFeature

/// A draw service over two decks, "First" and "Second", with colours of their
/// own, of which a test chooses the active one, and which can hold its next
/// answer until the test releases it.
actor SwitchingDrawService: CardDrawing, DailyCardDrawing {
  // MARK: Lifecycle

  init() async throws {
    let pack = try FixtureDeckSource.pack("fixture-deck")
    guard let text = String(bytes: pack.manifest, encoding: .utf8) else {
      throw CocoaError(.fileReadInapplicableStringEncoding)
    }

    var loaded: [ResolvedDeck] = []
    for (name, accent) in [("First", "#FFFFFF"), ("Second", "#FFFF00")] {
      let manifest = text
        .replacing("\"Fixture Deck\"", with: "\"\(name)\"")
        .replacing(/"accent": "[^"]*"/, with: "\"accent\": \"\(accent)\"")
        .replacing(/"gradient": \[[^\]]*\]/, with: "\"gradient\": [\"#0000\(name == "First" ? "10" : "20")\"]")
      let variant = DeckPack(
        directory: pack.directory,
        manifest: Data(manifest.utf8),
        baseText: pack.baseText,
        files: pack.files,
      )
      try await loaded.append(DeckLibrary(source: FixtureDeckSource(packs: [variant])).defaultDeck())
    }
    self.decks = loaded
  }

  // MARK: Internal

  /// Whether an answer is being held.
  var isHeld: Bool {
    gate != nil
  }

  func activeDeck() async -> ResolvedDeck {
    let deck = decks[active]
    await waitIfHeld()
    return deck
  }

  func draw() async -> CardDraw {
    let deck = decks[active]
    await waitIfHeld()
    let card = deck.cards[0]
    return CardDraw(
      card: card,
      orientation: .upright,
      deckName: deck.manifest.name,
      theme: deck.manifest.theme,
      imageURL: URL(filePath: "/switching/cards/\(card.position.rawValue).heic"),
      aspectRatio: deck.manifest.aspectRatio,
      drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
      entryID: SequentialIDs.id(1),
      saveError: nil,
    )
  }

  /// Today has no card until one is drawn.
  func cardOfTheDay(now _: Date, calendar _: Calendar) -> DailyCard? {
    nil
  }

  /// A draw like any other, stamped with a full moon.
  func drawCardOfTheDay(now _: Date, calendar _: Calendar) async -> DailyCard {
    await DailyCard(draw: draw(), moonPhase: .fullMoon)
  }

  /// Makes the deck at `index` the active one.
  func use(_ index: Int) {
    active = index
  }

  /// The colours of the deck at `index`.
  func theme(of index: Int) -> DeckTheme {
    decks[index].manifest.theme
  }

  /// The gradient Draw shows for the deck at `index`.
  func gradient(of index: Int) -> [DeckTint] {
    theme(of: index).gradient.map(DeckTint.init)
  }

  /// Holds the next answer, which is about the deck active when it was asked.
  func holdNext() {
    holdsNext = true
  }

  /// Lets the held answer go.
  func release() {
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private let decks: [ResolvedDeck]
  private var active = 0
  private var holdsNext = false
  private var gate: CheckedContinuation<Void, Never>?

  private func waitIfHeld() async {
    guard holdsNext else {
      return
    }

    holdsNext = false
    await withCheckedContinuation { gate = $0 }
  }
}
