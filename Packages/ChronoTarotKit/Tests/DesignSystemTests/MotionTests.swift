import Foundation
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
  func `the turn's spring has visibly settled when the reveal ends, so nothing snaps`() {
    // SwiftUI's spring with no bounce is critically damped, with angular
    // frequency 2π over its duration: the share of the turn still to go at
    // time t is (1 + ωt)e^(-ωt).
    let omega = 2 * Double.pi / Motion.seconds(Motion.turnPace)
    let time = omega * Motion.seconds(Motion.reveal)
    let remainingDegrees = 180 * (1 + time) * exp(-time)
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
  func `the card corner is a positive radius`() {
    #expect(Corner.card > 0)
  }
}
