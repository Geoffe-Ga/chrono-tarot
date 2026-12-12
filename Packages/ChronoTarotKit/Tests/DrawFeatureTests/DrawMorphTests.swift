import DesignSystem
import Journal
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// The orb that morphs into the card (docs/SPEC.md 6.3): a draw first morphs
/// the orb into the card's outline for ``Motion/morph``, then the card turns
/// over for ``Motion/reveal``. A tap skips both, quick reveal skips both, and
/// the morph is waited out on the injected clock like the reveal.
@MainActor
struct DrawMorphTests {
  @Test
  func `a draw starts with the orb morphing into the card's outline`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    #expect(model.phase == .morphing)
    let reveal = try #require(RevealScreen(model: model))
    #expect(reveal.showsOutline)
    #expect(!reveal.isSettled)
    #expect(!reveal.showsInfoButton)
    #expect(!reveal.showsSwipeHint)
    #expect(!reveal.showsReversedLabel)
    #expect(reveal.cardHint == .cardHintSkip, "a tap during the morph skips to the card")
  }

  @Test
  func `the morph is waited out on the clock before the turn, which is waited out after it`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.draw()
    await model.finishReveal()
    #expect(model.phase == .revealed)
    #expect(await clock.sleeps == [Motion.morph, Motion.reveal], "the morph comes before the reveal's own budget")
  }

  @Test
  func `a tap during the morph skips the morph and the turn, and opens nothing`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.draw()
    model.tapCard()
    #expect(model.phase == .revealed)
    #expect(model.destination == nil)
    await model.finishReveal()
    #expect(await clock.sleeps.isEmpty, "nothing is left to wait out")
  }

  @Test
  func `a tap while the morph is waited out ends the wait, and the card stays revealed`() async throws {
    let clock = GatedClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.draw()
    async let waiting: Void = model.finishReveal()
    // Bounded, so a model that never waits fails here rather than hanging.
    for _ in 0 ..< 10000 {
      if await clock.isHeld {
        break
      }
      await Task.yield()
    }
    let held = await clock.isHeld
    model.tapCard()
    await clock.release()
    await waiting
    #expect(held, "the morph should be waited out on the clock")
    #expect(model.phase == .revealed, "the morph's end must not turn a skipped card over again")
    #expect(await clock.sleeps == 1, "nothing is left to wait out after the skip")
  }

  @Test
  func `a morph whose task is cancelled is still morphing when Draw appears again`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await withTaskGroup(of: Void.self) { group in
      group.cancelAll()
      group.addTask { await model.finishReveal() }
    }
    #expect(model.phase == .morphing)
  }

  @Test
  func `a draw during the morph is ignored`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.draw()
    #expect(model.phase == .morphing)
    await model.draw()
    #expect(await journal.entries().count == 1, "a second activation during the morph must be ignored (FR-DRAW-7)")
    #expect(model.phase == .morphing)
  }

  @Test
  func `quick reveal skips the morph as well as the turn`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.quickReveal]), clock: clock)
    await model.draw()
    #expect(model.phase == .revealed)
    #expect(DrawScreen(model: model).stage == .card, "no outline, straight to the card")
    await model.finishReveal()
    #expect(await clock.sleeps.isEmpty)
  }

  @Test
  func `the stage shows the orb, then the outline, then the card, then the orb again`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    #expect(DrawScreen(model: model).stage == .orb)
    await model.draw()
    #expect(DrawScreen(model: model).stage == .outline)
    model.tapCard()
    #expect(DrawScreen(model: model).stage == .card)
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).stage == .orb)
  }

  @Test
  func `the card shows at full height while it turns over`() async throws {
    let model = try DrawModels.fixture(turnClock: InterruptedClock())
    await model.draw()
    await model.finishReveal()
    #expect(model.phase == .revealing, "the morph is over and the turn under way")
    #expect(DrawScreen(model: model).stage == .card)
    #expect(RevealScreen(model: model)?.showsOutline == false)
  }

  @Test
  func `a deck that failed has no stage: the failure screen replaces the orb`() async {
    let model = DrawModels.failing()
    await model.loadDeck()
    #expect(DrawScreen(model: model).stage == nil)
  }

  @Test
  func `a loaded deck tints the orb with its accent and paints its gradient`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    let theme = try await FixtureDeckSource.deck("fixture-deck").manifest.theme
    #expect(model.theme == theme)
    let screen = DrawScreen(model: model)
    #expect(screen.orbTint == DeckTint(theme.accent))
    #expect(screen.orbTint == DeckTint(red: 0xC9, green: 0xA2, blue: 0x27))
    #expect(screen.gradient == theme.gradient.map(DeckTint.init))
    #expect(screen.gradient.count == 3)
  }

  @Test
  func `while the deck loads the orb is neutral with a light glyph, over no gradient`() throws {
    let screen = try DrawScreen(model: DrawModels.fixture())
    #expect(screen.orbTint == nil, "nil draws the neutral token")
    #expect(screen.orbForeground == .light)
    #expect(screen.gradient.isEmpty)
  }

  @Test
  func `a draw before the deck's load has finished still brings the deck's theme`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    let theme = try await FixtureDeckSource.deck("fixture-deck").manifest.theme
    #expect(model.theme == theme)
    #expect(DrawScreen(model: model).orbTint == DeckTint(theme.accent))
  }

  @Test
  func `the gradient drifts behind the orb and the outline, and holds still behind the card`() async throws {
    let model = try DrawModels.fixture(turnClock: InterruptedClock())
    await model.loadDeck()
    #expect(DrawScreen(model: model).isGradientDrifting, "behind the orb")
    await model.draw()
    #expect(DrawScreen(model: model).isGradientDrifting, "behind the outline")
    await model.finishReveal()
    #expect(model.phase == .revealing)
    #expect(!DrawScreen(model: model).isGradientDrifting, "the card covers the stage while it turns")
    model.tapCard()
    #expect(!DrawScreen(model: model).isGradientDrifting, "and once it is revealed")
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).isGradientDrifting)
  }

  @Test
  func `UI tests tell the outline from the card`() async throws {
    let model = try DrawModels.fixture(turnClock: InterruptedClock())
    await model.draw()
    #expect(RevealScreen(model: model)?.cardIdentifier == "draw.outline")
    await model.finishReveal()
    #expect(model.phase == .revealing)
    #expect(RevealScreen(model: model)?.cardIdentifier == "draw.card")
    model.tapCard()
    #expect(RevealScreen(model: model)?.cardIdentifier == "draw.card")
  }

  @Test
  func `a deck that failed has no theme`() async {
    let model = DrawModels.failing()
    await model.loadDeck()
    #expect(model.theme == nil)
    #expect(DrawScreen(model: model).gradient.isEmpty)
  }

  @Test
  func `the orb's glyph is the shade that reads at 4.5 to 1 on the accent`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    let accent = try #require(model.theme?.accent)
    let screen = DrawScreen(model: model)
    #expect(screen.orbForeground == .dark, "dark on the fixture deck's gold")
    #expect(Contrast.ratio(of: .dark, on: accent) >= Contrast.minimumTextRatio)
  }

  @Test(arguments: [(Contrast.TextShade.light, OrbForeground.light), (.dark, .dark)])
  func `each text shade is the orb glyph of the same shade`(shade: Contrast.TextShade, expected: OrbForeground) {
    #expect(OrbForeground(shade) == expected)
  }

  @Test
  func `the draw view lays out the morph`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    _ = DrawView(model: model) { EmptyView() }.body
    await model.draw()
    #expect(model.phase == .morphing)
    _ = DrawView(model: model) { EmptyView() }.body
  }
}
