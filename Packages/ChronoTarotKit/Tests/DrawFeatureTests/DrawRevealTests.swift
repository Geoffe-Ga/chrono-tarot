import DesignSystem
import Journal
import Testing
import TestSupport
@testable import DrawFeature

/// The reveal (UX-1, FR-DRAW-4, FR-DRAW-5): a draw turns the card over, a tap
/// during the turn skips it, and only the revealed card opens detail. Done
/// returns to the revealed card; a swipe returns to the draw control.
@MainActor
struct DrawRevealTests {
  @Test
  func `before any draw the phase is idle, and a tap or the info button does nothing`() throws {
    let model = try DrawModels.fixture()
    #expect(model.phase == .idle)
    model.tapCard()
    model.showInfo()
    #expect(model.phase == .idle)
    #expect(model.destination == nil)
  }

  @Test
  func `a draw starts the reveal rather than finishing it`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    #expect(model.phase == .morphing, "a draw should start the reveal, not finish it")
    let card = try #require(model.revealedCard)
    #expect(card.name == model.revealedTitle)
  }

  @Test
  func `a tap during the reveal skips to the revealed card without opening detail`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.tapCard()
    #expect(model.phase == .revealed)
    #expect(model.destination == nil, "the skipping tap must not also open card detail")
  }

  @Test
  func `the turn finishes after sleeping exactly Motion.reveal on the injected clock`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.draw()
    // The morph is over; DrawMorphTests covers waiting it out.
    model.phase = .revealing
    await model.finishReveal()
    #expect(model.phase == .revealed)
    #expect(await clock.sleeps == [Motion.reveal])
  }

  /// The card's turn waits on a clock of its own, so a Debug hook can hold
  /// the turn and leave the morph alone, whatever either lasts (re: #134).
  @Test
  func `the morph waits on the reveal clock and the card's turn on the turn clock`() async throws {
    let clock = RecordingClock()
    let turnClock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock, turnClock: turnClock)
    await model.draw()
    await model.finishReveal()
    #expect(model.phase == .revealed)
    // A draw from the revealed card turns over at once, on the turn clock.
    await model.draw()
    await model.finishReveal()
    #expect(model.phase == .revealed)
    #expect(await clock.sleeps == [Motion.morph])
    #expect(await turnClock.sleeps == [Motion.reveal, Motion.reveal])
  }

  @Test
  func `finishing the reveal when no card is turning over does not wait`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.finishReveal()
    #expect(model.phase == .idle)
    await model.draw()
    model.tapCard()
    await model.finishReveal()
    #expect(model.phase == .revealed)
    #expect(await clock.sleeps.isEmpty)
  }

  @Test
  func `a reveal whose task is cancelled leaves the card turning over`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await withTaskGroup(of: Void.self) { group in
      // As SwiftUI cancels the view's task when Draw disappears mid-reveal.
      group.cancelAll()
      group.addTask { await model.finishReveal() }
    }
    #expect(model.phase == .morphing, "the reveal resumes when Draw appears again")
  }

  @Test
  func `a tap on the revealed card opens its detail, and Done returns to the revealed card`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.tapCard()
    let card = try #require(model.revealedCard)
    #expect(model.destination == .cardDetail(card))
    model.dismissDetail()
    #expect(model.destination == nil)
    #expect(model.phase == .revealed)
  }

  @Test
  func `the info button opens detail only once the card is revealed`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.showInfo()
    #expect(model.destination == nil, "the info button is not offered while the card turns over")
    await model.finishReveal()
    model.showInfo()
    let card = try #require(model.revealedCard)
    #expect(model.destination == .cardDetail(card))
  }

  @Test
  func `a system dismissal clears the destination through its setter`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    model.destination = nil
    #expect(model.destination == nil)
    #expect(model.phase == .revealed)
  }

  @Test
  func `a vertical swipe on the card returns to the draw control, and a sideways one does not`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.swipeCard(width: 60, height: 10)
    #expect(model.phase == .revealed, "a sideways swipe belongs to the pages")
    model.swipeCard(width: 10, height: -60)
    #expect(model.phase == .idle)
    #expect(model.revealedCard != nil, "the last card is kept; only the screen changes")
  }

  @Test
  func `returning to the draw control closes detail`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    model.returnToDrawControl()
    #expect(model.phase == .idle)
    #expect(model.destination == nil)
  }

  @Test
  func `a new draw closes detail and starts a new reveal`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    let first = model.revealedCard
    await model.draw()
    #expect(model.destination == nil)
    // No orb is on screen to morph from, so the new card turns over at once
    // in the old one's place (re: #133).
    #expect(model.phase == .revealing)
    #expect(model.revealedCard != first)
  }

  @Test
  func `a draw while the card is turning over is ignored`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.draw()
    await model.draw()
    #expect(await journal.entries().count == 1, "a second activation during the reveal must be ignored")
    #expect(model.phase == .morphing)
  }

  @Test
  func `the card is saved before its reveal starts`() async throws {
    let journal = GatedJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    async let drawing: Void = model.draw()
    while await !journal.isHeld {
      await Task.yield()
    }
    #expect(model.phase == .idle, "the reveal must not start while the save is still running (FR-DRAW-4)")
    #expect(model.revealedCard == nil)
    await journal.release()
    await drawing
    #expect(model.phase == .morphing)
    #expect(await journal.entries().count == 1)
  }

  @Test
  func `a deck that failed to load leaves the phase idle`() async {
    let model = DrawModels.failing()
    await model.draw()
    #expect(model.phase == .idle)
    #expect(model.revealedCard == nil)
    #expect(model.deckStatus == .failed)
  }

  @Test
  func `a draw that was not saved still reveals`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    #expect(model.phase == .morphing)
    #expect(model.saveStatus == .notSaved)
  }

  @Test
  func `a deck load that starts again at every swap between the draw control and the card changes nothing`(
  ) async throws {
    // What DrawView must never do (its tasks hang on the stack, not on a
    // screen), done here on purpose: even then the pack is read once, the
    // card keeps turning, and nothing is announced.
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let log = AnnouncementLog()
    let model = DrawModels.over(source, log: log)
    await model.loadDeck()
    await model.draw()
    await model.loadDeck()
    #expect(model.phase == .morphing)
    await model.finishReveal()
    model.swipeCard(width: 0, height: -60)
    await model.loadDeck()
    await model.draw()
    await model.loadDeck()
    #expect(await source.loads == 1, "the deck is read once however often the screens swap")
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
    #expect(model.phase == .morphing)
    #expect(log.posted.isEmpty)
  }
}
