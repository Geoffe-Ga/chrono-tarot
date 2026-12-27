import Foundation
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// The card of the day on Draw (docs/SPEC.md 7.5, docs/adr/0032): invited,
/// drawn only when the wearer taps the invitation, then shown with its stamp.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DrawDailyTests {
  // MARK: Internal

  @Test
  func `the control claims nothing until the journal answers, then invites`() async throws {
    let model = try DrawModels.fixture()
    #expect(model.dailyStatus == .unknown)
    #expect(DrawScreen(model: model).dailyControl?.title == .dailyUnknown)
    await model.refreshCardOfTheDay()
    #expect(model.dailyStatus == .invitation)
    #expect(DrawScreen(model: model).dailyControl?.title == .dailyInvitation)
    #expect(DrawScreen(model: model).dailyControl?.stamp == nil)
  }

  /// FR-DAY-3: however often Draw asks, and whatever day it is, nothing is
  /// drawn, saved or shown.
  @Test
  func `refreshing never draws, on any day`() async throws {
    let journal = SteeredJournalStore()
    let time = SettableNow(DrawModels.now)
    let model = try DrawModels.fixture(journal: journal, now: time.date)
    for later in 0 ..< 3 {
      time.move(to: DrawModels.now.addingTimeInterval(Double(later) * Self.day))
      await model.refreshCardOfTheDay()
      await model.completeRequestedDraw()
    }
    #expect(await journal.saves == 0)
    #expect(model.phase == .idle)
    #expect(model.revealedCard == nil)
    #expect(!model.isDrawing)
  }

  @Test
  func `a tap on the invitation draws, saves and reveals today's card with its stamp`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.refreshCardOfTheDay()
    model.requestCardOfTheDay()
    #expect(model.isDrawing)
    #expect(DrawScreen(model: model).dailyControl?.isOffered == false, "the control waits while the draw runs")
    await model.completeRequestedDraw()
    #expect(model.phase == .morphing, "the ceremony runs, as for any draw")
    #expect(RevealScreen(model: model)?.stamp == nil, "no stamp until the card is face up")
    await model.finishReveal()
    let entry = try #require(await journal.entries().first)
    #expect(entry.kind == .daily)
    let phase = try #require(entry.moonPhase(in: DrawModels.calendar))
    #expect(model.revealedCard?.name == entry.cardTitle)
    #expect(model.revealedTitle == entry.cardTitle)
    #expect(RevealScreen(model: model)?.stamp == phase)
    #expect(model.savedDraws == 1, "the Journal reloads")
    #expect(model.drawFeedback == 1)
    #expect(model.revealFeedback == 1)
    #expect(DrawScreen(model: model).dailyControl == nil, "no control over the card")
    model.returnToDrawControl()
    let control = try #require(DrawScreen(model: model).dailyControl)
    #expect(control == DailyControl(status: .drawn(phase), isOffered: true))
    #expect(control.title == .dailyDrawn)
    #expect(control.symbolName == phase.symbolName)
    #expect(control.stamp == DrawCopy.moonPhase(phase))
  }

  /// The second look is no draw: the card is face up at once, with no
  /// haptic, and its note can be edited.
  @Test
  func `a tap once it is drawn shows the same card at once, with its note, and saves nothing more`() async throws {
    let journal = SteeredJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    try await DrawModels.drawDaily(by: model)
    let first = model.revealedCard
    let id = try #require(model.revealedEntryID)
    model.returnToDrawControl()
    _ = try await journal.setNote("Kept.", forEntry: id)
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.phase == .revealed, "face up at once")
    #expect(model.revealedCard == first)
    #expect(model.revealedEntryID == id)
    #expect(model.revealedNote == "Kept.")
    #expect(model.canEditNote)
    #expect(model.saveStatus == .saved)
    #expect(model.savedDraws == 1)
    #expect(model.drawFeedback == 1)
    #expect(model.revealFeedback == 1)
    #expect(await journal.saves == 1)
  }

  /// The day turned after the control last asked. The tap finds no card,
  /// and must not draw one: the wearer asked to see yesterday's.
  @Test
  func `a tap on yesterday's card draws nothing and brings back the invitation`() async throws {
    let journal = SteeredJournalStore()
    let time = SettableNow(DrawModels.now)
    let model = try DrawModels.fixture(journal: journal, now: time.date)
    try await DrawModels.drawDaily(by: model)
    model.returnToDrawControl()
    time.move(to: DrawModels.now.addingTimeInterval(Self.day))
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.phase == .idle)
    #expect(model.dailyStatus == .invitation)
    #expect(await journal.saves == 1, "nothing was drawn")
    model.requestCardOfTheDay()
    // A turn the first draw never freed would hold this one for ever.
    try await Call { await model.completeRequestedDraw() }.value("the new day's card is drawn")
    #expect(await journal.saves == 2, "the invitation draws the new day's card")
  }

  /// Before the journal has answered, the control invites nobody, so a tap
  /// only looks.
  @Test
  func `a tap before the journal has answered draws nothing`() async throws {
    let journal = SteeredJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.dailyStatus == .invitation)
    #expect(model.phase == .idle)
    #expect(await journal.saves == 0)
  }

  @Test
  func `the day turning over a card on show leaves the card, and the invitation is behind it`() async throws {
    let time = SettableNow(DrawModels.now)
    let model = try DrawModels.fixture(now: time.date)
    try await DrawModels.drawDaily(by: model)
    let shown = model.revealedCard
    time.move(to: DrawModels.now.addingTimeInterval(Self.day))
    await model.refreshCardOfTheDay()
    #expect(model.phase == .revealed)
    #expect(model.revealedCard == shown)
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).dailyControl?.title == .dailyInvitation)
  }

  @Test
  func `quick reveal shows the card of the day at once with one haptic, as any draw`() async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.quickReveal]))
    await model.refreshCardOfTheDay()
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.phase == .revealed)
    #expect(model.drawFeedback == 0)
    #expect(model.revealFeedback == 1)
  }

  /// FR-DAY-4: the orb is for ordinary cards, whether or not today has one.
  @Test
  func `the orb draws an ordinary card without a stamp, and today's card is left as it was`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    try await DrawModels.drawDaily(by: model)
    model.returnToDrawControl()
    let status = model.dailyStatus
    await model.draw()
    await model.finishReveal()
    #expect(model.revealedCard?.stamp == nil)
    #expect(RevealScreen(model: model)?.stamp == nil)
    #expect(model.dailyStatus == status)
    let kinds = await journal.entries().map(\.kind)
    #expect(Set(kinds) == [.daily, .ordinary])
  }

  @Test
  func `a tap while a draw runs or a card is on show is ignored`() async throws {
    let journal = SteeredJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.refreshCardOfTheDay()
    model.requestDraw()
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.revealedCard?.stamp == nil, "the draw under way was the orb's")
    model.requestCardOfTheDay()
    #expect(!model.isDrawing)
    await model.finishReveal()
    model.requestCardOfTheDay()
    #expect(!model.isDrawing)
    #expect(await journal.saves == 1)
  }

  /// A read asked for before the card was drawn answers after it: "none
  /// today" is by then false.
  @Test
  func `a read overtaken by the draw does not bring the invitation back`() async throws {
    let service = try await HeldDailyService(deck: FixtureDeckSource.deck("fixture-deck"))
    let model = DrawModels.serving(service)
    model.dailyStatus = .invitation
    async let read: Void = model.refreshCardOfTheDay()
    try await waitUntil("the service holds the call") { await service.isHeld }
    model.requestCardOfTheDay()
    await model.completeRequestedDraw()
    #expect(model.dailyStatus == .drawn(.fullMoon))
    await service.release()
    await read
    #expect(model.dailyStatus == .drawn(.fullMoon))
  }

  /// `ImageRenderer` presses no button, so the wiring is read: the control
  /// stands in the gear's row, and its failure plays the failure haptic.
  @Test
  func `the control beside the gear asks for the card of the day`() throws {
    let view = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/DrawView.swift")
    #expect(view.contains("DailyCardButton(control: daily, action: model.requestCardOfTheDay)"))
    #expect(view.contains(".sensoryFeedback(Haptics.failed, trigger: model.dailyFailures)"))
    #expect(view.contains("showsDailyUnreadable: screen.showsDailyUnreadable,"))
  }

  // MARK: Private

  private static let day = 86400.0
}
