import DrawService
import Foundation
import Journal
import TarotCore
import TestSupport

/// The real draw service, whose next answer about today's card can be held
/// after the journal was read, as a slow deck lookup would hold it, so a
/// test can save a note between the two.
actor LateDailyService: CardDrawing, DailyCardDrawing {
  // MARK: Lifecycle

  init(wrapping service: LibraryDrawService) {
    self.service = service
  }

  // MARK: Internal

  /// Whether an answer is being held.
  var isHeld: Bool {
    gate.isHeld
  }

  /// Holds the next answer about today's card.
  func holdNextAnswer() {
    holdsNext = true
  }

  /// Lets the held answer go.
  func release() {
    gate.release()
  }

  func activeDeck() async throws(DrawServiceError) -> ResolvedDeck {
    try await service.activeDeck()
  }

  func draw() async throws(DrawServiceError) -> CardDraw {
    try await service.draw()
  }

  func cardOfTheDay(now: Date, calendar: Calendar) async throws(JournalError) -> DailyCard? {
    let answer = try await service.cardOfTheDay(now: now, calendar: calendar)
    if holdsNext {
      holdsNext = false
      await gate.hold()
    }
    return answer
  }

  func drawCardOfTheDay(now: Date, calendar: Calendar) async throws(DailyDrawError) -> DailyCard {
    try await service.drawCardOfTheDay(now: now, calendar: calendar)
  }

  // MARK: Private

  private let service: LibraryDrawService
  private let gate = Gate()
  private var holdsNext = false
}
