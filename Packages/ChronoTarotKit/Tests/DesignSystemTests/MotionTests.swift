import SwiftUI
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
  func `a reversed card turns upside down within the turn, so it lies reversed when the face settles`() {
    // The turn runs from the back (180) to the face (0), and a reversed
    // card's half turn in its own plane runs with it.
    #expect(Self.plane(angle: 180, style: .turnOver, isReversed: true) == 0)
    #expect(Self.plane(angle: 90, style: .turnOver, isReversed: true) == 90)
    #expect(Self.plane(angle: 0, style: .turnOver, isReversed: true) == 180, "settled means reversed, no more motion")
  }

  @Test
  func `with Reduce Motion a reversed card lies upside down from the first frame of the cross-fade`() {
    for angle in [180.0, 90, 0] {
      #expect(Self.plane(angle: angle, style: .crossFade, isReversed: true) == 180, "at \(angle)° of the fade")
    }
  }

  @Test
  func `an upright card never turns in its own plane`() {
    for style in [RevealStyle.turnOver, .crossFade] {
      for angle in [180.0, 90, 0] {
        #expect(Self.plane(angle: angle, style: style, isReversed: false) == 0)
      }
    }
  }

  /// Card detail shows a reversed card's art lying as the reveal landed it,
  /// turned a half turn in its own plane, and an upright card's as it is
  /// (owner ruling 3 on #29, re: #128).
  @Test
  func `card detail lays the art the way the reveal lands it, in either style`() {
    for style in [RevealStyle.turnOver, .crossFade] {
      for isReversed in [true, false] {
        #expect(
          CardFace.planeRotation(isReversed: isReversed) == Self.plane(angle: 0, style: style, isReversed: isReversed),
          "reversed \(isReversed), \(style)",
        )
      }
    }
    #expect(CardFace.planeRotation(isReversed: true) == 180)
    #expect(CardFace.planeRotation(isReversed: false) == 0)
  }

  /// Nothing moves on a dimmed screen (UX-6): whatever the stage moves
  /// into while the screen is dimmed in Always On, it moves at once, in
  /// either style (re: #137).
  @Test(arguments: [MorphStyle.morph, .crossFade])
  func `nothing on the stage is animated while the screen is dimmed`(style: MorphStyle) {
    for phase in [DrawStagePhase.orb, .outline, .card] {
      #expect(Motion.animation(into: phase, style: style, isLuminanceReduced: true) == nil, "into \(phase)")
    }
  }

  @Test
  func `the card corner is a positive radius`() {
    #expect(Corner.card > 0)
  }

  // MARK: Private

  /// The card's rotation in its own plane at `angle` through the turn.
  private static func plane(angle: Double, style: RevealStyle, isReversed: Bool) -> Double {
    TurningCard<EmptyView, EmptyView>.planeRotation(angle: angle, style: style, isReversed: isReversed)
  }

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
