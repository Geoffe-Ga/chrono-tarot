import DrawService
import Foundation
import TarotCore

/// A draw service whose first read of today's card is held until the test
/// releases it, and then answers what was true when it was asked: that today
/// has none. Every draw answers at once, so a test can draw today's card
/// while an older read is still under way.
///
/// The held read also ends when its task is cancelled, so a test over its
/// time limit leaves nothing waiting.
actor HeldDailyService: CardDrawing, DailyCardDrawing {
  // MARK: Lifecycle

  /// A service whose every draw turns up the first card of `deck`.
  init(deck: ResolvedDeck) {
    self.draws = GatedDrawService(deck: deck)
  }

  // MARK: Internal

  /// Whether the first read is being held.
  private(set) var isHeld = false

  /// Lets the held read answer.
  func release() {
    isHeld = false
  }

  func activeDeck() async -> ResolvedDeck {
    await draws.activeDeck()
  }

  func draw() async -> CardDraw {
    await draws.release()
    return await draws.draw()
  }

  func cardOfTheDay(now _: Date, calendar _: Calendar) async -> DailyCard? {
    isHeld = true
    while isHeld, !Task.isCancelled {
      await Task.yield()
    }
    return nil
  }

  func drawCardOfTheDay(now _: Date, calendar _: Calendar) async -> DailyCard {
    await DailyCard(draw: draw(), moonPhase: .fullMoon)
  }

  // MARK: Private

  private let draws: GatedDrawService
}
