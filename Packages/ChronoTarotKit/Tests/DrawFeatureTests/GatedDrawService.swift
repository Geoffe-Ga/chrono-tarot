import DrawService
import Foundation
import TarotCore

/// A draw service that holds its first draw until the test releases it, so a
/// test can act while that draw is still in the service (FR-DRAW-7).
///
/// Every later draw answers at once. A model that wrongly starts a second
/// draw then shows up as a second draw counted, not as a test that hangs.
actor GatedDrawService: CardDrawing, DailyCardDrawing {
  // MARK: Lifecycle

  /// A service whose every draw turns up the first card of `deck`.
  init(deck: ResolvedDeck) {
    self.deck = deck
  }

  // MARK: Internal

  /// How many draws were asked for.
  private(set) var draws = 0

  /// Whether the first draw is being held.
  var isHeld: Bool {
    gate != nil
  }

  func activeDeck() -> ResolvedDeck {
    deck
  }

  func draw() async -> CardDraw {
    draws += 1
    if draws == 1, !released {
      await withCheckedContinuation { gate = $0 }
    }
    let card = deck.cards[0]
    return CardDraw(
      card: card,
      orientation: .upright,
      deckName: deck.manifest.name,
      theme: deck.manifest.theme,
      imageURL: URL(filePath: "/gated/cards/\(card.position.rawValue).heic"),
      aspectRatio: deck.manifest.aspectRatio,
      drawnAt: Self.drawnAt,
      entryID: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(truncatingIfNeeded: draws))),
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

  /// Lets the first draw answer.
  func release() {
    released = true
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private static let drawnAt = Date(timeIntervalSince1970: 1_800_000_000)

  private let deck: ResolvedDeck
  private var released = false
  private var gate: CheckedContinuation<Void, Never>?
}
