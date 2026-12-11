import Testing
@testable import DesignSystem

/// The reveal's timing and style (UX-1, UX-2).
struct MotionTests {
  // MARK: Internal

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
  func `the turn's spring has visibly settled when the reveal ends, so nothing snaps`() {
    // SwiftUI's spring with no bounce is critically damped, with angular
    // frequency 2π over its duration: the share of the turn still to go at
    // time t is (1 + ωt)e^(-ωt).
    let omega = 2 * Double.pi / Motion.seconds(Motion.turnPace)
    let time = omega * Motion.seconds(Motion.reveal)
    let remainingDegrees = 180 * (1 + time) / Self.exponential(time)
    #expect(remainingDegrees < 0.5, "the card is \(remainingDegrees)° from face up when the reveal ends")
    #expect(Motion.turnPace < Motion.reveal)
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
  func `a reversed card turns upside down on the turn's spring, and with Reduce Motion it does not move`() {
    #expect(Motion.reversal(for: .turnOver) == Motion.animation(for: .turnOver))
    #expect(Motion.reversal(for: .crossFade) == nil, "with Reduce Motion the card lies reversed without turning")
  }

  @Test
  func `a reversed card lies upside down once it shows, and only then`() {
    #expect(RevealingCard.rotation(isReversed: true, isSettled: true) == 180)
    #expect(RevealingCard.rotation(isReversed: true, isSettled: false) == 0, "not while the back still shows")
    #expect(RevealingCard.rotation(isReversed: false, isSettled: true) == 0)
  }

  @Test
  func `the card corner is a positive radius`() {
    #expect(Corner.card > 0)
  }

  // MARK: Private

  /// e to the power `power`, as (1 + power/2²⁰) squared twenty times, which is
  /// accurate to a few parts in 10⁵ here and needs no maths library.
  private static func exponential(_ power: Double) -> Double {
    var value = 1 + power / 1_048_576
    for _ in 0 ..< 20 {
      value *= value
    }
    return value
  }
}
