import Testing
@testable import DesignSystem

/// The reveal's timing and style (UX-1, UX-2).
struct MotionTests {
  @Test
  func `the reveal lasts at most 1.2 seconds`() {
    #expect(Motion.reveal > .zero)
    #expect(Motion.reveal <= .milliseconds(1200))
  }

  @Test
  func `the reveal is the owner's 0.8 second turn`() {
    #expect(Motion.reveal == .milliseconds(800))
    #expect(Motion.seconds(Motion.reveal) == 0.8)
  }

  @Test
  func `with Reduce Motion on, the 3D turn becomes a cross-fade`() {
    #expect(RevealStyle(reduceMotion: true) == .crossFade)
    #expect(RevealStyle(reduceMotion: false) == .turnOver)
  }

  @Test
  func `each reveal style has its own animation`() {
    #expect(Motion.animation(for: .turnOver) != Motion.animation(for: .crossFade))
  }

  @Test
  func `the card corner is a positive radius`() {
    #expect(Corner.card > 0)
  }
}
