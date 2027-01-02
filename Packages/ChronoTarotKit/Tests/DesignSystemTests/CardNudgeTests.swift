import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// The card's bounce, which shows that it can be scrolled.
@MainActor
struct CardNudgeTests {
  @Test
  func `a wearer seems stuck after the owner's 8 seconds`() {
    #expect(Motion.stuck == .seconds(8))
  }

  /// A few times, gently: three bounces, as the animation plays them, none higher than a notice, and
  /// over well before the next could begin.
  @Test
  func `the bounce is short and gentle, and comes to rest`() {
    #expect(Motion.nudgeLifts.count == 3)
    #expect(Motion.nudgeLifts.allSatisfy { $0 > 0 && $0 <= Spacing.large })
    #expect(Motion.nudgeLifts == Motion.nudgeLifts.sorted(by: >), "each is a little less than the last")
    #expect(Motion.nudge == Motion.nudgeBeat * 2 * Motion.nudgeLifts.count)
    #expect(Motion.nudge < Motion.stuck)
  }

  @Test
  func `nothing bounces once the hint is over, with Reduce Motion or in Always On`() {
    #expect(CardNudge.lifts(isOn: true, reduceMotion: false, isLuminanceReduced: false))
    #expect(!CardNudge.lifts(isOn: false, reduceMotion: false, isLuminanceReduced: false))
    #expect(!CardNudge.lifts(isOn: true, reduceMotion: true, isLuminanceReduced: false))
    #expect(!CardNudge.lifts(isOn: true, reduceMotion: false, isLuminanceReduced: true))
  }

  @Test
  func `a lifted view is drawn higher and keeps its place`() throws {
    let square = Palette.onDeck.frame(width: 20, height: 20).nudged()
    let rest = try #require(Rendered.drawnBox(of: square, width: 20, height: 20))
    let lifted = try #require(Rendered.drawnBox(of: square.environment(\.nudgeLift, 10), width: 20, height: 20))
    #expect(rest == CGRect(x: 0, y: 0, width: 20, height: 20))
    #expect(lifted == CGRect(x: 0, y: -10, width: 20, height: 20))
    let size = try #require(Rendered.size(of: square.environment(\.nudgeLift, 10)))
    #expect(size == CGSize(width: 20, height: 20))
  }

  @Test
  func `what bounces lies at rest until it is asked`() throws {
    let square = Palette.onDeck.frame(width: 20, height: 20).nudged().nudges(1, isOn: true)
    #expect(try #require(Rendered.drawnBox(of: square, width: 20, height: 20)).minY == 0)
  }
}
