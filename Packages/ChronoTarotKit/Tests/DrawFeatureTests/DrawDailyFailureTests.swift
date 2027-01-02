import DesignSystem
import Journal
import SwiftUI
import Testing
import TestSupport
@testable import DrawFeature

/// The card of the day when something fails or is gone (docs/adr/0032): a
/// save, the journal, or a deck. The wearer is never told something false.
@MainActor
struct DrawDailyFailureTests {
  // MARK: Internal

  /// FR-DRAW-4: the card is shown and said not to be saved, and the app does
  /// not remember it as today's, since the journal is the only record.
  @Test
  func `a daily card that is not saved is said not to be, and today still has none`() async throws {
    let journal = SteeredJournalStore()
    await journal.refuseSaves(true)
    let log = AnnouncementLog()
    let model = try DrawModels.fixture(journal: journal, log: log)
    try await DrawModels.drawDaily(by: model)
    #expect(model.revealedCard?.stamp != nil)
    #expect(model.saveStatus == .notSaved)
    #expect(model.unsavedDraws == 1)
    #expect(model.savedDraws == 0)
    #expect(!model.canEditNote)
    #expect(log.posted == [.notSaved])
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).dailyControl?.title == .dailyInvitation)
  }

  @Test
  func `when the journal cannot be read, a tap says so and draws nothing, and an ordinary draw still works`(
  ) async throws {
    let log = AnnouncementLog()
    let model = try DrawModels.fixture(journal: UnavailableJournalStore(), log: log)
    await model.refreshCardOfTheDay()
    #expect(model.dailyStatus == .unknown)
    #expect(!DrawScreen(model: model).showsDailyUnreadable, "nothing is said until the wearer asks")
    #expect(log.posted.isEmpty)
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.phase == .idle)
    #expect(model.revealedCard == nil)
    #expect(DrawScreen(model: model).showsDailyUnreadable)
    #expect(model.dailyFailures == 1)
    #expect(log.posted == [.dailyUnreadable])
    #expect(model.canDraw, "the deck has not failed")
    await model.draw()
    #expect(!model.showsDailyUnreadable, "the next request clears the line")
    #expect(model.revealedCard != nil)
    #expect(model.revealedCard?.stamp == nil)
  }

  /// The journal stopped answering after the invitation was shown.
  @Test
  func `an invitation the journal can no longer answer draws nothing, and the line goes when it answers`(
  ) async throws {
    let journal = RecoveringJournalStore(failures: 1)
    let model = try DrawModels.fixture(journal: journal)
    model.dailyStatus = .invitation
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.dailyStatus == .unknown)
    #expect(model.showsDailyUnreadable)
    #expect(model.revealedCard == nil)
    await model.refreshCardOfTheDay()
    #expect(model.dailyStatus == .invitation)
    #expect(!model.showsDailyUnreadable)
  }

  @Test
  func `a deck that cannot load shows the deck's failure, with no card of the day to tap`() async {
    let journal = SteeredJournalStore()
    let model = DrawModels.failing(journal: journal)
    model.dailyStatus = .invitation
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.deckStatus == .failed)
    #expect(DrawScreen(model: model).dailyControl == nil)
    model.requestCardOfTheDay()
    #expect(!model.isDrawing, "FR-DRAW-8")
    #expect(await journal.saves == 0)
  }

  /// FR-JRN-10: the words the journal kept, no art, and the colours of the
  /// deck in use now.
  @Test
  func `today's card from a deck that is gone shows as the journal kept it, with its art said to be missing`(
  ) async throws {
    let entry = JournalEntry.fixture(
      cardTitle: "XIII",
      drawnAt: DrawModels.now,
      deckName: "Gone Deck",
      timeZoneID: "GMT",
      deckID: "gone",
      kind: .daily,
    )
    let model = try DrawModels.fixture(journal: SteeredJournalStore(holding: [entry]))
    await model.loadDeck()
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    let detail = try #require(model.revealedCard)
    #expect(detail.name == "XIII")
    #expect(detail.deckName == "Gone Deck")
    #expect(detail.keywords.isEmpty)
    #expect(detail.imageURL == nil)
    #expect(detail.aspectRatio == 11.0 / 19.0)
    #expect(detail.stamp != nil)
    let art = CardDetailView(
      detail: detail,
      note: nil,
      isArtOpen: .constant(false),
      editNote: Self.nothing,
      done: Self.nothing,
    ).art
    #expect(art.imageURL == nil)
    #expect(art.unavailableLabel == DrawCopy.artUnavailable.string)
    #expect(model.shownTheme == model.theme, "the deck in use lends its colours")
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
  }

  // MARK: Private

  private static func nothing() {
    // A test of what detail shows opens and closes nothing.
  }
}
