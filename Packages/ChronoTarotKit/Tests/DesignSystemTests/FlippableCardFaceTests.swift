import Foundation
import Testing
import TestSupport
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
    #expect(FlippableCardFace.layers(isReversed: false, style: .turnOver) == .init(turn: 0, reversed: 0))
    #expect(FlippableCardFace.layers(isReversed: true, style: .turnOver) == .init(turn: 180, reversed: 0))
  }

  @Test
  func `with Reduce Motion nothing turns and the reversed art fades in over the upright`() {
    #expect(FlippableCardFace.layers(isReversed: false, style: .crossFade) == .init(turn: 0, reversed: 0))
    #expect(FlippableCardFace.layers(isReversed: true, style: .crossFade) == .init(turn: 0, reversed: 1))
  }

  /// At every angle of the half turn the framed card, scaled as
  /// ``FittedTurn`` scales it, fits within the frame it lies in upright, so
  /// it never overflows the screen's edges edge on (re: #158).
  @Test(arguments: [0.0, 15, 45, 60, 90, 120, 135, 165, 180])
  func `the turning card fits inside its upright frame at every angle`(degrees: Double) {
    for aspectRatio in [11.0 / 19.0, 0.6, 1.0, 1.5] {
      let scale = FittedTurn.scale(degrees: degrees, aspectRatio: aspectRatio)
      let (width, height) = Self.boundingBox(degrees: degrees, aspectRatio: aspectRatio, scale: scale)
      #expect(width <= aspectRatio + 1e-9, "\(degrees)° at \(aspectRatio) is \(width) wide")
      #expect(height <= 1 + 1e-9, "\(degrees)° at \(aspectRatio) is \(height) tall")
      #expect(scale > 0 && scale <= 1)
    }
  }

  /// The card is only made smaller as far as it must be, so it is full size
  /// upright and reversed, and as large as fits edge on.
  @Test
  func `the turning card is full size when it settles, and as large as fits edge on`() {
    let aspectRatio = 11.0 / 19.0
    #expect(abs(FittedTurn.scale(degrees: 0, aspectRatio: aspectRatio) - 1) < 1e-9)
    #expect(abs(FittedTurn.scale(degrees: 180, aspectRatio: aspectRatio) - 1) < 1e-9)
    #expect(abs(FittedTurn.scale(degrees: 90, aspectRatio: aspectRatio) - aspectRatio) < 1e-9)
    #expect(abs(FittedTurn.scale(degrees: 90, aspectRatio: 1.5) - 1 / 1.5) < 1e-9)
    #expect(abs(FittedTurn.scale(degrees: 45, aspectRatio: 1) - 1 / 2.0.squareRoot()) < 1e-9)
  }

  @Test
  func `the turn animates its angle`() {
    var turn = FittedTurn(degrees: 0, aspectRatio: 0.6)
    turn.animatableData = 90
    #expect(turn.degrees == 90)
    #expect(turn.animatableData == 90)
  }

  @Test
  func `the flip lasts its own token, shorter than the reveal`() {
    #expect(Motion.flip == .milliseconds(400))
    #expect(Motion.flip > .zero)
    #expect(Motion.flip < Motion.reveal)
  }

  @Test(arguments: [RevealStyle.turnOver, .crossFade])
  func `nothing animates the flip while the screen is dimmed in Always On`(style: RevealStyle) {
    #expect(Motion.animation(forFlip: style, isLuminanceReduced: true) == nil)
  }

  /// The views apply what the tests above decide, which building a body
  /// cannot check: the face turns its art through ``FittedTurn``, and the
  /// turn both rotates and scales it (re: #158); and VoiceOver reads art
  /// that is gone by the label the face decides (#39).
  @Test(arguments: [
    ("FlippableCardFace.swift", ".modifier(FittedTurn(degrees: layers.turn, aspectRatio: aspectRatio))"),
    (
      "FlippableCardFace.swift",
      ".modifier(UnavailableArtLabel(label: Self.spokenLabel(unavailableLabel, imageURL: imageURL, art: art.art)))",
    ),
    ("FittedTurn.swift", ".rotationEffect(.degrees(degrees))"),
    ("FittedTurn.swift", ".scaleEffect(Self.scale(degrees: degrees, aspectRatio: aspectRatio))"),
  ])
  func `the views apply the turn the tests decide`(file: String, application: String) throws {
    let source = try String(contentsOf: Self.sources.appending(path: file), encoding: .utf8)
    let lines = source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    #expect(lines.contains(application), "\(file) must apply \(application), as a line of its own")
  }

  @Test(arguments: [false, true])
  func `the face keeps which way up it lies, and lays out`(isReversed: Bool) {
    let face = FlippableCardFace(imageURL: Self.url, aspectRatio: 11.0 / 19.0, isReversed: isReversed)
    #expect(face.isReversed == isReversed)
    _ = face.body
  }

  // MARK: Private

  private static let url = URL(filePath: "/nowhere/cards/major.00.heic")

  /// DesignSystem's sources, as written in the repository.
  private static let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/DesignSystem")

  /// The width and height of the box around a card `aspectRatio` wide and
  /// one tall, scaled by `scale` and turned `degrees` in its own plane.
  private static func boundingBox(degrees: Double, aspectRatio: Double, scale: Double) -> (Double, Double) {
    let radians = degrees * .pi / 180
    let cosine = abs(Foundation.cos(radians))
    let sine = abs(Foundation.sin(radians))
    return (scale * (aspectRatio * cosine + sine), scale * (aspectRatio * sine + cosine))
  }
}
