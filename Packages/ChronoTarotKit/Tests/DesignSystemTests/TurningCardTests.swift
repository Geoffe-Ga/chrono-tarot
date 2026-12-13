import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// Draw's reveal turns the card over in 3D (UX-1), and a reversed card also
/// makes a half turn in its own plane on the same angle. Partway through, the
/// card, foreshortened by the 3D turn and turned off its axis in its plane,
/// is wider and taller than the frame it lies in upright, and the turn's
/// perspective makes its near edge taller still, upright or reversed. So the
/// reveal scales it to fit at every frame, and it is full size when it
/// settles (re: #187, #192). With Reduce Motion nothing turns and nothing is
/// scaled (UX-2).
struct TurningCardTests {
  // MARK: Internal

  /// At every angle of the reveal, the card's projected box, scaled as the
  /// reveal scales it, lies within its upright frame, either way up and in
  /// either style.
  @Test(arguments: [0.0, 10, 15, 30, 45, 59.7, 60, 75, 89, 90, 91, 120, 135, 150, 165, 179, 180])
  func `the revealing card fits inside its upright frame at every angle`(angle: Double) {
    for aspectRatio in Self.aspectRatios {
      for style in [RevealStyle.turnOver, .crossFade] {
        for isReversed in [false, true] {
          let fit = Self.fit(angle: angle, style: style, isReversed: isReversed, aspectRatio: aspectRatio)
          let (width, height) = Self.boundingBox(
            angle: angle,
            style: style,
            isReversed: isReversed,
            aspectRatio: aspectRatio,
            scale: fit,
          )
          let label = "\(angle)° at \(aspectRatio), reversed \(isReversed), \(style)"
          #expect(width <= aspectRatio + 1e-9, "\(label) is \(width) wide")
          #expect(height <= 1 + 1e-9, "\(label) is \(height) tall")
          #expect(fit > 0 && fit <= 1, "\(label) is scaled \(fit)")
        }
      }
    }
  }

  /// The card is made only as much smaller as it must be: one side of its
  /// box touches the frame whenever it is scaled at all.
  @Test(arguments: [10.0, 30, 45, 60, 90, 120, 150, 170])
  func `the reversed card is only as small as it must be`(angle: Double) {
    for aspectRatio in Self.aspectRatios {
      let fit = Self.fit(angle: angle, style: .turnOver, isReversed: true, aspectRatio: aspectRatio)
      let (width, height) = Self.boundingBox(
        angle: angle,
        style: .turnOver,
        isReversed: true,
        aspectRatio: aspectRatio,
        scale: fit,
      )
      let touches = abs(width - aspectRatio) < 1e-9 || abs(height - 1) < 1e-9
      #expect(fit == 1 || touches, "\(angle)° at \(aspectRatio) is scaled \(fit) to \(width) by \(height)")
    }
  }

  @Test
  func `the reversed card is full size face down and face up, and as large as fits between`() {
    let aspectRatio = 11.0 / 19.0
    #expect(Self.fit(angle: 180, style: .turnOver, isReversed: true, aspectRatio: aspectRatio) == 1)
    #expect(Self.fit(angle: 0, style: .turnOver, isReversed: true, aspectRatio: aspectRatio) == 1)
    // A card a wide and 1 tall, turned θ with perspective 1, has its eye
    // max(a, 1) away, so its near edge, (a/2) sin θ nearer, is magnified by
    // 1/(1 − (a/2) sin θ / max(a, 1)): for this card, 1/(1 − (11/38) sin θ).
    // At 30° the card shows cos² 30° = 3/4 of its width across, a/(3a/4 + 1/2)
    // = 44/71 without perspective, and its near edge is 76/65 as tall: 44/71 · 65/76.
    let atThirty = Self.fit(angle: 30, style: .turnOver, isReversed: true, aspectRatio: aspectRatio)
    #expect(abs(atThirty - 715 / 1349) < 1e-12)
    // Edge on it is a line one card high lying across the frame, its near
    // end 38/27 as far out: a · 27/38.
    let edgeOn = Self.fit(angle: 90, style: .turnOver, isReversed: true, aspectRatio: aspectRatio)
    #expect(abs(edgeOn - 297 / 722) < 1e-12)
    // A wide card's eye is 1.5 away and its near edge 0.75 nearer, so twice as far out: 1.5/2.
    #expect(abs(Self.fit(angle: 90, style: .turnOver, isReversed: true, aspectRatio: 1.5) - 0.75) < 1e-12)
    // A square card at 45° shows √½ of its width, turned 135°: 1/(½ + √½) = 2(√2 − 1),
    // and its near edge is magnified by 1/(1 − √2/4).
    let square = Self.fit(angle: 45, style: .turnOver, isReversed: true, aspectRatio: 1)
    #expect(abs(square - 2 * (2.0.squareRoot() - 1) * (1 - 2.0.squareRoot() / 4)) < 1e-12)
  }

  /// The upright reveal only narrows the card, but its near edge grows
  /// taller, so it is made exactly that much smaller: 1 − (a/2) |sin θ| /
  /// max(a, 1), full size face down and face up, and smallest edge on.
  @Test(arguments: [0.0, 30, 60, 90, 120, 150, 180])
  func `the upright reveal is made as much smaller as its near edge grows`(angle: Double) {
    for aspectRatio in Self.aspectRatios {
      let fit = Self.fit(angle: angle, style: .turnOver, isReversed: false, aspectRatio: aspectRatio)
      let expected = 1 - aspectRatio / 2 / max(aspectRatio, 1) * abs(Foundation.sin(angle * .pi / 180))
      #expect(abs(fit - expected) < 1e-12, "\(angle)° at \(aspectRatio): \(fit), not \(expected)")
    }
    let edgeOn = Self.fit(angle: 90, style: .turnOver, isReversed: false, aspectRatio: 11.0 / 19.0)
    #expect(abs(edgeOn - 27 / 38) < 1e-12)
  }

  /// With Reduce Motion the card lies still, upright or reversed, so the
  /// cross-fade is never scaled (UX-2).
  @Test(arguments: [0.0, 30, 60, 90, 120, 150, 180])
  func `a cross-fade is never scaled`(angle: Double) {
    for aspectRatio in Self.aspectRatios {
      #expect(Self.fit(angle: angle, style: .crossFade, isReversed: false, aspectRatio: aspectRatio) == 1)
      #expect(Self.fit(angle: angle, style: .crossFade, isReversed: true, aspectRatio: aspectRatio) == 1)
    }
  }

  /// The shared fit: a card showing `foreshortening` of its width, turned in
  /// its own plane, is scaled to just fit its frame when it shows all of it,
  /// as card detail's flip is, and is never made larger than full size, nor
  /// smaller, when it shows less.
  @Test(arguments: [0.0, 30, 45, 90, 135, 180])
  func `the shared fit just fits the frame when the card shows its whole width`(degrees: Double) {
    for aspectRatio in Self.aspectRatios {
      let whole = FittedTurn.scale(degrees: degrees, aspectRatio: aspectRatio, foreshortening: 1)
      let (width, height) = Self.planeBox(degrees: degrees, width: aspectRatio)
      let expected = min(1, aspectRatio / width, 1 / height)
      #expect(abs(whole - expected) < 1e-12, "\(degrees)° at \(aspectRatio): \(whole), not \(expected)")
      for foreshortening in [0.0, 0.25, 0.5, 1] {
        let fit = FittedTurn.scale(degrees: degrees, aspectRatio: aspectRatio, foreshortening: foreshortening)
        #expect(fit > 0 && fit <= 1, "\(degrees)° at \(aspectRatio), showing \(foreshortening): \(fit)")
        #expect(fit >= whole - 1e-12, "showing less of its width never makes the card smaller")
        let flat = FittedTurn.scale(
          degrees: degrees,
          aspectRatio: aspectRatio,
          foreshortening: foreshortening,
          perspective: 0,
        )
        #expect(flat == fit, "no perspective is the default, as card detail's flip turns only in its plane")
      }
    }
  }

  /// Perspective magnifies the box the card would have without it by the
  /// near edge's magnification, so the shared fit shrinks by exactly that.
  @Test(arguments: [0.0, 0.25, 0.5, 1])
  func `the shared fit shrinks by the near edge's magnification`(foreshortening: Double) {
    for aspectRatio in Self.aspectRatios {
      for degrees in [0.0, 45, 90, 135] {
        let flat = FittedTurn.scale(degrees: degrees, aspectRatio: aspectRatio, foreshortening: foreshortening)
        let (width, height) = Self.planeBox(degrees: degrees, width: aspectRatio * foreshortening)
        let magnification = Self.magnification(aspectRatio: aspectRatio, foreshortening: foreshortening)
        let expected = min(1, aspectRatio / (magnification * width), 1 / (magnification * height))
        let fit = FittedTurn.scale(
          degrees: degrees,
          aspectRatio: aspectRatio,
          foreshortening: foreshortening,
          perspective: 1,
        )
        #expect(abs(fit - expected) < 1e-12, "\(degrees)° at \(aspectRatio), showing \(foreshortening)")
        #expect(fit <= flat, "perspective never makes the card larger")
      }
    }
  }

  /// A perspective of 2 or more puts the eye at or within the near edge of a
  /// square or wider card turned edge on, which no scale keeps within its
  /// frame, so the card is made nothing, never turned inside out by a
  /// negative scale. Below 2 every card fits at some scale above nothing.
  @Test(arguments: [2.0, 3, 10])
  func `a perspective past the near edge makes the card nothing, never negative`(perspective: Double) {
    for aspectRatio in [1.0, 1.5] {
      let fit = FittedTurn.scale(degrees: 0, aspectRatio: aspectRatio, foreshortening: 0, perspective: perspective)
      #expect(fit == 0, "perspective \(perspective) at \(aspectRatio): \(fit)")
    }
    let below = FittedTurn.scale(degrees: 0, aspectRatio: 1, foreshortening: 0, perspective: 1.9)
    #expect(abs(below - 0.05) < 1e-12)
  }

  @Test @MainActor
  func `the turn animates its angle`() {
    var card = TurningCard(
      angle: 180,
      style: .turnOver,
      isReversed: true,
      aspectRatio: 11.0 / 19.0,
      face: EmptyView(),
      back: EmptyView(),
    )
    card.animatableData = 30
    #expect(card.angle == 30)
    #expect(card.animatableData == 30)
  }

  /// The view applies what the tests above decide, which building a body
  /// cannot check: the reveal turns the card over about its vertical axis
  /// with the perspective the fit models, and scales the turned card by its
  /// fit (re: #187, #192).
  @Test(arguments: [
    ".rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: Self.perspective)",
    ".rotation3DEffect(.degrees(Self.edgeOn * 2), axis: (x: 0, y: 1, z: 0))",
    ".rotationEffect(.degrees(Self.planeRotation(angle: angle, style: style, isReversed: isReversed)))",
    ".scaleEffect(Self.fit(angle: angle, style: style, isReversed: isReversed, aspectRatio: aspectRatio))",
  ])
  func `the reveal applies the turn and the fit the tests decide`(application: String) throws {
    let source = try String(contentsOf: Self.sources.appending(path: "TurningCard.swift"), encoding: .utf8)
    let lines = source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    #expect(lines.contains(application), "TurningCard.swift must apply \(application), as a line of its own")
  }

  // MARK: Private

  private static let aspectRatios = [11.0 / 19.0, 0.6, 1.0, 1.5]

  /// DesignSystem's sources, as written in the repository.
  private static let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/DesignSystem")

  private static func fit(angle: Double, style: RevealStyle, isReversed: Bool, aspectRatio: Double) -> Double {
    TurningCard<EmptyView, EmptyView>.fit(angle: angle, style: style, isReversed: isReversed, aspectRatio: aspectRatio)
  }

  /// The width and height of the box, about its centre, around a card
  /// `aspectRatio` wide and one tall, scaled by `scale`, turned `angle`
  /// about its vertical axis with motion (which shows |cos angle| of its
  /// width, its near edge magnified by the turn's perspective) and then
  /// turned in its own plane as the reveal turns it. The near edge's corners
  /// lie farthest from the centre however the plane turns them, so the box
  /// is the flat one magnified.
  private static func boundingBox(
    angle: Double,
    style: RevealStyle,
    isReversed: Bool,
    aspectRatio: Double,
    scale: Double,
  ) -> (Double, Double) {
    let shown = style == .turnOver ? abs(Foundation.cos(angle * .pi / 180)) : 1
    let plane = TurningCard<EmptyView, EmptyView>.planeRotation(angle: angle, style: style, isReversed: isReversed)
    let (width, height) = planeBox(degrees: plane, width: aspectRatio * shown)
    let perspective = style == .turnOver ? magnification(aspectRatio: aspectRatio, foreshortening: shown) : 1
    return (scale * perspective * width, scale * perspective * height)
  }

  /// How much farther from its centre the near edge of a card `aspectRatio`
  /// wide and one tall is drawn when turned about its vertical axis to show
  /// `foreshortening` of its width with SwiftUI's perspective 1, which puts
  /// the eye max(width, height) from the card: the near edge is (a/2) sin θ
  /// nearer the eye.
  private static func magnification(aspectRatio: Double, foreshortening: Double) -> Double {
    let sine = (1 - foreshortening * foreshortening).squareRoot()
    return 1 / (1 - aspectRatio / 2 * sine / max(aspectRatio, 1))
  }

  /// The width and height of the box around a card `width` wide and one
  /// tall, turned `degrees` in its own plane.
  private static func planeBox(degrees: Double, width: Double) -> (Double, Double) {
    let radians = degrees * .pi / 180
    let cosine = abs(Foundation.cos(radians))
    let sine = abs(Foundation.sin(radians))
    return (width * cosine + sine, width * sine + cosine)
  }
}
