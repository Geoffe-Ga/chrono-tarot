import DesignSystem
import Testing
@testable import DrawFeature

/// The gradient behind the orb drifts only where someone can see it move
/// (UX-6, re: #134). Held still, it freezes where it is, which is
/// DesignSystem's DriftTimeTests' (re: #152). Behind the card it holds still
/// in DrawMorphTests, and in Always On in DrawAlwaysOnTests.
@MainActor
struct DrawGradientTests {
  /// Nothing drifts where no one can see it move: behind the Settings sheet
  /// (re: #134).
  @Test
  func `the gradient holds still behind the Settings sheet, and drifts again once it is dismissed`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    #expect(DrawScreen(model: model).isGradientDrifting)
    model.showSettings()
    #expect(DrawScreen(model: model).stage == .orb, "the orb is still under the sheet")
    #expect(!DrawScreen(model: model).isGradientDrifting, "the sheet covers the gradient")
    model.destination = nil
    #expect(DrawScreen(model: model).isGradientDrifting)
  }

  /// Nor while another page is on screen (re: #134).
  @Test
  func `the gradient holds still while Draw is off screen, and drifts again when it returns`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    #expect(model.isOnScreen, "the app opens on Draw")
    model.noteOnScreen(false)
    #expect(!model.isOnScreen)
    #expect(!DrawScreen(model: model).isGradientDrifting, "no one sees another page's gradient")
    model.noteOnScreen(true)
    #expect(DrawScreen(model: model).isGradientDrifting)
  }
}
