import Foundation
import Journal
import Testing
import TestSupport
@testable import DrawFeature

/// Entries deleted in the Journal while a tap on the invitation is answered
/// (re: #242). What the tap drew is shown, as any draw is, and what it only
/// found is not shown once it is gone.
@MainActor
struct DrawDailyDeleteTests {
  // MARK: Internal

  /// The invitation was out of date: today had a card after all.
  @Test(.timeLimit(.minutes(1)))
  func `a card the invitation found, deleted before it could be shown, is invited again and not redrawn`(
  ) async throws {
    let journal = SteeredJournalStore()
    let service = try Self.service(over: journal)
    let model = DrawModels.serving(service)
    await model.refreshCardOfTheDay()
    try #require(model.dailyStatus == .invitation)
    try await journal.append(.fixture(drawnAt: DrawModels.now, kind: .daily))
    await Self.answerRequest(of: model, over: service) {
      await journal.deleteAll()
      model.entriesDeletedInJournal()
    }
    #expect(model.phase == .idle)
    #expect(model.revealedCard == nil)
    #expect(model.dailyStatus == .invitation)
    #expect(await journal.saves == 1, "only the card found: the tap drew no other")
  }

  /// The wearer asked for the card just drawn, so they see it, but it is not
  /// today's any more.
  @Test(.timeLimit(.minutes(1)))
  func `a card just drawn and deleted before its reveal is shown, and today is invited again`() async throws {
    let journal = SteeredJournalStore()
    let service = try Self.service(over: journal)
    let model = DrawModels.serving(service)
    await model.refreshCardOfTheDay()
    await Self.answerRequest(of: model, over: service) {
      await journal.deleteAll()
      model.entriesDeletedInJournal()
    }
    #expect(model.revealedCard != nil)
    #expect(model.savedDraws == 1)
    #expect(model.dailyStatus == .invitation)
    #expect(await journal.saves == 1)
  }

  // MARK: Private

  private static func service(over journal: any JournalStore) throws -> LateDailyService {
    try LateDailyService(
      wrapping: DrawModels.service(over: FixtureDeckSource.fixtures("fixture-deck"), journal: journal),
    )
  }

  /// Has the wearer ask `model` for today's card, and runs `change` while
  /// `service` holds its answer.
  private static func answerRequest(
    of model: DrawModel,
    over service: LateDailyService,
    during change: () async -> Void,
  ) async {
    await service.holdNextAnswer()
    model.requestCardOfTheDay()
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeRequestedDraw() }
      while await !service.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await change()
      await service.release()
    }
  }
}
