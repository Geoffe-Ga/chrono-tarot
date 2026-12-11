import Journal
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// What the settings change on Draw (FR-SET-1, UX-1, FR-DRAW-3): quick
/// reveal skips the turn, a reversed card is shown reversed, the swipe hint
/// stays retired across launches, and the gear opens Settings.
@MainActor
struct DrawSettingsTests {
  // MARK: Internal

  @Test
  func `with quick reveal on, a draw shows the card revealed without waiting on the clock`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.quickReveal]), clock: clock)
    await model.draw()
    #expect(model.phase == .revealed, "quick reveal has no turn to wait out (UX-1)")
    await model.finishReveal()
    #expect(model.phase == .revealed)
    #expect(await clock.sleeps.isEmpty, "quick reveal must not wait on the clock at all")
    #expect(RevealScreen(model: model)?.isSettled == true)
  }

  @Test
  func `quick reveal is read on every draw, so turning it on applies from the next draw`() async throws {
    let settings = InMemorySettingsStore()
    let model = try DrawModels.fixture(settings: settings)
    await model.draw()
    #expect(model.phase == .revealing, "with quick reveal off the card turns over")
    model.returnToDrawControl()
    await settings.set(.quickReveal, to: true)
    await model.draw()
    #expect(model.phase == .revealed)
    model.returnToDrawControl()
    await settings.set(.quickReveal, to: false)
    await model.draw()
    #expect(model.phase == .revealing, "and turning it off brings the turn back")
  }

  @Test
  func `with quick reveal on, a second draw while the first is in the service is still ignored`() async throws {
    let service = try await GatedDrawService(deck: FixtureDeckSource.deck("fixture-deck"))
    let model = DrawModel(
      service: service,
      settings: InMemorySettingsStore(on: [.quickReveal]),
      clock: ImmediateClock(),
    )
    async let first: Void = model.draw()
    while await !service.isHeld {
      await Task.yield()
    }
    await model.draw()
    await service.release()
    await first
    #expect(await service.draws == 1, "a second activation in progress must be ignored (FR-DRAW-7)")
    #expect(model.phase == .revealed)
  }

  @Test
  func `with quick reveal on, the card is still saved before it shows`() async throws {
    let journal = GatedJournalStore()
    let model = try DrawModels.fixture(journal: journal, settings: InMemorySettingsStore(on: [.quickReveal]))
    async let drawing: Void = model.draw()
    while await !journal.isHeld {
      await Task.yield()
    }
    #expect(model.phase == .idle, "the card must not show while the save is still running (FR-DRAW-4)")
    await journal.release()
    await drawing
    #expect(model.phase == .revealed)
  }

  @Test
  func `with reversals on, a reversed draw is shown reversed, with its reversed meaning`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal, settings: InMemorySettingsStore(on: [.reversals]))
    let card = try await Self.firstReversed(by: model)
    #expect(card.orientation == .reversed)
    #expect(card.meaning == model.revealed?.reversed.text)
    let entries = await journal.entries()
    #expect(entries.last?.orientation == .reversed, "the journal keeps the card the way it was shown")
  }

  @Test
  func `a reversed card is turned and labelled only once it is face up, and an upright one never`() async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals]))
    _ = try await Self.firstReversed(by: model)
    let turning = try #require(RevealScreen(model: model))
    #expect(turning.isReversed)
    #expect(!turning.showsReversedLabel, "the label waits until the face shows")
    await model.finishReveal()
    let revealed = try #require(RevealScreen(model: model))
    #expect(revealed.isReversed)
    #expect(revealed.showsReversedLabel, "reversed is said in words, never by turning alone (A11Y-4)")
    let upright = try DrawModels.fixture()
    await upright.draw()
    await upright.finishReveal()
    let screen = try #require(RevealScreen(model: upright))
    #expect(!screen.isReversed)
    #expect(!screen.showsReversedLabel)
  }

  @Test
  func `a reversed card skipped mid-turn, or shown by quick reveal, is at once settled, reversed and labelled`(
  ) async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals]))
    _ = try await Self.firstReversed(by: model)
    #expect(RevealScreen(model: model)?.isReversed == true, "the turn itself carries the half turn")
    model.tapCard()
    let skipped = try #require(RevealScreen(model: model))
    #expect(skipped.isSettled && skipped.isReversed && skipped.showsReversedLabel)
    let quick = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    _ = try await Self.firstReversed(by: quick)
    let shown = try #require(RevealScreen(model: quick))
    #expect(shown.isSettled && shown.isReversed && shown.showsReversedLabel)
  }

  @Test
  func `putting the card away by swipe retires the swipe hint and remembers it`() async throws {
    let settings = InMemorySettingsStore()
    let model = try DrawModels.fixture(settings: settings)
    await model.draw()
    await model.finishReveal()
    model.swipeCard(width: 0, height: -60)
    #expect(model.isSwipeHintRetired)
    await model.rememberSwipeHint()
    #expect(await settings.isOn(.swipeHintRetired))
  }

  @Test
  func `putting the card away with VoiceOver's Back to Draw retires the swipe hint too`() async throws {
    let settings = InMemorySettingsStore()
    let model = try DrawModels.fixture(settings: settings)
    await model.draw()
    await model.finishReveal()
    #expect(RevealScreen(model: model)?.showsSwipeHint == true)
    model.returnToDrawControl()
    #expect(model.phase == .idle)
    #expect(model.isSwipeHintRetired, "the VoiceOver action teaches the same thing the swipe does (re: #121)")
    await model.rememberSwipeHint()
    #expect(await settings.isOn(.swipeHintRetired))
    await model.draw()
    await model.finishReveal()
    #expect(RevealScreen(model: model)?.showsSwipeHint == false)
  }

  @Test
  func `a hint retired at an earlier launch is not shown again`() async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.swipeHintRetired]))
    #expect(!model.isSwipeHintRetired, "nothing is read before the first draw")
    await model.draw()
    await model.finishReveal()
    #expect(model.isSwipeHintRetired)
    #expect(RevealScreen(model: model)?.showsSwipeHint == false)
  }

  @Test
  func `remembering the hint before it is retired writes nothing`() async throws {
    let settings = InMemorySettingsStore()
    let model = try DrawModels.fixture(settings: settings)
    await model.rememberSwipeHint()
    #expect(await !settings.isOn(.swipeHintRetired))
  }

  @Test
  func `a retired hint is never brought back by a draw that reads the settings before they are written`(
  ) async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.returnToDrawControl()
    // The view's task has not written the retirement yet.
    await model.draw()
    #expect(model.isSwipeHintRetired)
  }

  @Test
  func `the gear opens Settings as a sheet, and the sheet's dismissal clears it`() async throws {
    let model = try DrawModels.fixture()
    model.showSettings()
    #expect(model.destination == .settings)
    _ = DrawView(model: model) { EmptyView() }.body
    // The sheet's binding writes nil when the system dismisses it, and a
    // draw that follows finds nothing presented.
    model.destination = nil
    await model.draw()
    #expect(model.destination == nil)
    #expect(model.phase == .revealing)
  }

  @Test
  func `while a draw runs the gear is hidden and ignored, so the reveal cannot shut a sheet just opened`(
  ) async throws {
    let model = try DrawModels.fixture()
    model.requestDraw()
    #expect(!DrawScreen(model: model).showsSettingsButton)
    model.showSettings()
    #expect(model.destination == nil, "Settings must not open while the draw is in progress")
    await model.completeRequestedDraw()
    #expect(model.phase == .revealing)
  }

  @Test
  func `the gear is offered at the draw control and while the deck has failed, but not over the card`(
  ) async throws {
    let model = try DrawModels.fixture()
    #expect(DrawScreen(model: model).showsSettingsButton)
    await model.draw()
    #expect(!DrawScreen(model: model).showsSettingsButton, "the card is shown at full height")
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).showsSettingsButton)
    let failed = DrawModels.failing()
    await failed.loadDeck()
    #expect(DrawScreen(model: failed).content == .deckFailed(isRetrying: false))
    #expect(DrawScreen(model: failed).showsSettingsButton, "Settings is reachable while the deck has failed")
    failed.showSettings()
    #expect(failed.destination == .settings)
  }

  // MARK: Private

  /// Draws with `model` until a card comes up reversed, and returns it while
  /// it is still turning over. Seed 7 turns one up within the first few
  /// draws.
  private static func firstReversed(by model: DrawModel) async throws -> CardDetail {
    for _ in 0 ..< 10 {
      await model.draw()
      if let card = model.revealedCard, card.orientation == .reversed {
        return card
      }
      model.returnToDrawControl()
    }
    return try #require(nil as CardDetail?, "seed 7 should turn up a reversed card within ten draws")
  }
}
