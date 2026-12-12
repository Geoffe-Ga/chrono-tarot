import Foundation
import SwiftUI
import Testing
@testable import DesignSystem

/// A card in detail flips between upright and reversed (FR-REF-4): with
/// motion its art turns a half turn in its own plane, and with Reduce Motion
/// the reversed art fades in and nothing turns (UX-2). The flip's time is a
/// token (DS-7), and nothing moves in Always On (UX-6).
@MainActor
struct FlippableCardFaceTests {
  // MARK: Internal

  @Test
  func `with motion the art turns a half turn when reversed and none when upright`() {
    #expect(FlippableCardFace.layers(isReversed: false, style: .turnOver) == .init(turn: 0, turning: 1, reversed: 0))
    #expect(FlippableCardFace.layers(isReversed: true, style: .turnOver) == .init(turn: 180, turning: 1, reversed: 0))
  }

  @Test
  func `with Reduce Motion nothing turns and the reversed art fades in`() {
    #expect(FlippableCardFace.layers(isReversed: false, style: .crossFade) == .init(turn: 0, turning: 1, reversed: 0))
    #expect(FlippableCardFace.layers(isReversed: true, style: .crossFade) == .init(turn: 0, turning: 0, reversed: 1))
  }

  @Test(arguments: [RevealStyle.turnOver, .crossFade], [false, true])
  func `exactly one layer of art shows once the flip settles`(style: RevealStyle, isReversed: Bool) {
    let layers = FlippableCardFace.layers(isReversed: isReversed, style: style)
    #expect(layers.turning + layers.reversed == 1)
  }

  @Test
  func `the flip lasts its own token, shorter than the reveal`() {
    #expect(Motion.flip == .milliseconds(400))
    #expect(Motion.flip > .zero)
    #expect(Motion.flip < Motion.reveal)
  }

  @Test
  func `the flip turns with a spring, or fades evenly with Reduce Motion`() {
    #expect(Motion.animation(forFlip: .turnOver, isLuminanceReduced: false) == .spring(duration: 0.4))
    #expect(Motion.animation(forFlip: .crossFade, isLuminanceReduced: false) == .easeInOut(duration: 0.4))
  }

  @Test(arguments: [RevealStyle.turnOver, .crossFade])
  func `nothing animates the flip while the screen is dimmed in Always On`(style: RevealStyle) {
    #expect(Motion.animation(forFlip: style, isLuminanceReduced: true) == nil)
  }

  @Test(arguments: [false, true])
  func `the face keeps which way up it lies, and lays out`(isReversed: Bool) {
    let face = FlippableCardFace(imageURL: Self.url, aspectRatio: 11.0 / 19.0, isReversed: isReversed)
    #expect(face.isReversed == isReversed)
    _ = face.body
  }

  // MARK: Private

  private static let url = URL(filePath: "/nowhere/cards/major.00.heic")
}
