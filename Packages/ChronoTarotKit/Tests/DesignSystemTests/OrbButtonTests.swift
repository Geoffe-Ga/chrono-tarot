import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// The draw orb as a raised button (docs/SPEC.md 6.3, #281): it sinks and
/// dims under a finger, and stands on a base.
@MainActor
struct OrbButtonTests {
  // MARK: Internal

  @Test
  func `a press sinks the orb most of the way down its base and dims it`() {
    let press = OrbPress(isPressed: true, reduceMotion: false)
    #expect(press.sink > 0 && press.sink < OrbMetrics.baseShare, "it never covers the whole base")
    #expect(press.dim == OrbPress.dimming)
    let rest = OrbPress(isPressed: false, reduceMotion: false)
    #expect(rest.sink == 0 && rest.dim == 0)
  }

  @Test
  func `with Reduce Motion a press dims the orb and does not move it`() {
    let press = OrbPress(isPressed: true, reduceMotion: true)
    #expect(press.sink == 0)
    #expect(press.dim == OrbPress.dimming)
    #expect(Motion.animation(forPress: true) == .easeInOut(duration: 0.2))
    #expect(Motion.animation(forPress: false) == .spring(duration: 0.2, bounce: 0.35))
  }

  /// Seen on white, a white orb's base shows, half as bright, just under
  /// the orb's foot, 50 points from its middle, and not over its head.
  @Test
  func `the base shows under the orb's foot`() throws {
    let foot = try #require(Self.base(at: 54).first)
    let head = try #require(Self.base(at: -48).first)
    #expect((120 ... 135).contains(foot), "\(foot)")
    #expect(head > 220, "\(head)")
  }

  /// `ImageRenderer` presses no button, so what the style applies is read:
  /// the same dome, press and base on glass and on the opaque fill.
  @Test
  func `the style applies the press to the face and the place, and the base stays`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/Glass/OrbButtonStyle.swift")
    let body = try #require(Repository.block(startingWith: "func makeBody", in: lines))
    let surface = try #require(body.firstIndex(of: ".modifier(surface)"))
    let sink = try #require(body.firstIndex(of: ".offset(y: diameter * press.sink)"))
    let base = try #require(body.firstIndex(of: ".background { OrbBase(diameter: diameter, fill: fill) }"))
    let face = try #require(body.firstIndex(of: "OrbFace(diameter: diameter, dim: press.dim)"))
    #expect(face < surface, "over glass, the face would be drawn under it")
    #expect(surface < sink && sink < base, "the base does not sink with the orb")
    #expect(body.contains(".animation(Motion.animation(forPress: reduceMotion), value: configuration.isPressed)"))
  }

  // MARK: Private

  /// The colour, on white, of a white orb's base 100 points across, `height`
  /// points below the orb's middle.
  private static func base(at height: Double) -> [UInt8] {
    Rendered.middleColor(of: ZStack {
      Palette.orbLight
      OrbBase(diameter: 100, fill: Palette.orbLight).offset(y: -height)
    })
  }
}
