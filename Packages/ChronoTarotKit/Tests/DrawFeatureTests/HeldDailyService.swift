import DrawService
import Foundation
import TarotCore
import TestSupport

/// A draw service whose first read of today's card is held until the test
/// releases it, and then answers what was true when it was asked: that today
/// has none. Every draw answers at once, so a test can draw today's card
/// while an older read is still under way.
actor HeldDailyService: CardDrawing, DailyCardDrawing {
  // MARK: Lifecycle

  /// A service whose every draw turns up the first card of `deck`.
  init(deck: ResolvedDeck) {
    self.draws = GatedDrawService(deck: deck)
  }

  // MARK: Internal

  /// Whether the first read is being held.
  var isHeld: Bool {
    gate.isHeld
  }

  /// Lets the held read answer.
  func release() {
    gate.release()
  }

  func activeDeck() async -> ResolvedDeck {
    await draws.activeDeck()
  }

  func draw() async -> CardDraw {
    await draws.release()
    return await draws.draw()
  }

  func cardOfTheDay(now _: Date, calendar _: Calendar) async -> DailyCard? {
    await gate.hold()
    return nil
  }

  func drawCardOfTheDay(now _: Date, calendar _: Calendar) async -> DailyCard {
    await DailyCard(draw: draw(), moonPhase: .fullMoon)
  }

  // MARK: Private

  private let draws: GatedDrawService
  private let gate = Gate()
}
