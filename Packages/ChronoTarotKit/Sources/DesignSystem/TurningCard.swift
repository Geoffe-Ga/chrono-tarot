import Foundation
import SwiftUI

/// A card at `angle` degrees through its turn: 180 shows the back, 0 the face.
///
/// SwiftUI animates `angle`, so the face replaces the back exactly when the
/// card is edge on. With Reduce Motion the angle drives a cross-fade instead.
///
/// A reversed card makes its half turn in its own plane on the same angle,
/// so it lies upside down exactly when the turn ends, and a card that starts
/// face up starts reversed. With Reduce Motion it lies reversed throughout.
///
/// Partway through, a reversed card turned off its axis in its own plane
/// is wider and taller than the frame it lies in upright, and the turn's
/// perspective draws the near edge of any card taller than the frame, so it
/// is made as much smaller as it must be to stay within it (re: #187, #192).
struct TurningCard<Face: View, Back: View>: View, @MainActor Animatable {
  // MARK: Internal

  /// A half turn, from the back to the face, or from upright to reversed.
  nonisolated static var halfTurn: Double {
    180
  }

  /// The perspective the reveal turns the card over with: SwiftUI's own
  /// default, which puts the eye the card's longer side away from it.
  nonisolated static var perspective: Double {
    1
  }

  var angle: Double
  let style: RevealStyle
  let isReversed: Bool
  /// The card's width over its height, which the fit keeps it within.
  let aspectRatio: Double
  let face: Face
  let back: Back

  var animatableData: Double {
    get { angle }
    set { angle = newValue }
  }

  var body: some View {
    turned
      .rotationEffect(.degrees(Self.planeRotation(angle: angle, style: style, isReversed: isReversed)))
      .scaleEffect(Self.fit(angle: angle, style: style, isReversed: isReversed, aspectRatio: aspectRatio))
  }

  /// How far the card is turned in its own plane at `angle` through the
  /// turn, in degrees: none for an upright card; for a reversed one, from
  /// none on its back to a half turn on its face, or a half turn throughout
  /// a cross-fade, so nothing turns with Reduce Motion on (UX-2).
  nonisolated static func planeRotation(angle: Double, style: RevealStyle, isReversed: Bool) -> Double {
    guard isReversed else {
      return 0
    }

    switch style {
    case .turnOver: return halfTurn - angle
    case .crossFade: return halfTurn
    }
  }

  /// The scale at which the card, at `angle` through the turn, stays within
  /// the frame it lies in upright: the 3D turn shows |cos angle| of its
  /// width, its near edge magnified by the turn's perspective, and the plane
  /// rotation turns what it shows. Even an upright card, which only narrows,
  /// is made smaller as its near edge grows taller (re: #192). A cross-fade
  /// turns nothing, so it stays full size.
  nonisolated static func fit(angle: Double, style: RevealStyle, isReversed: Bool, aspectRatio: Double) -> Double {
    let foreshortening: Double =
      switch style {
      case .turnOver: abs(Foundation.cos(angle * .pi / 180))
      case .crossFade: 1
      }
    return FittedTurn.scale(
      degrees: planeRotation(angle: angle, style: style, isReversed: isReversed),
      aspectRatio: aspectRatio,
      foreshortening: foreshortening,
      perspective: perspective,
    )
  }

  // MARK: Private

  /// The angle at which the card is edge on to the wearer. Computed, because
  /// a generic type cannot store a static property.
  private static var edgeOn: Double {
    90
  }

  @ViewBuilder
  private var turned: some View {
    switch style {
    case .turnOver:
      let showsFace = angle < Self.edgeOn
      ZStack {
        face.opacity(showsFace ? 1 : 0)
        back
          .rotation3DEffect(.degrees(Self.edgeOn * 2), axis: (x: 0, y: 1, z: 0))
          .opacity(showsFace ? 0 : 1)
      }
      .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: Self.perspective)

    case .crossFade:
      let backShare = min(max(angle / (Self.edgeOn * 2), 0), 1)
      ZStack {
        face.opacity(1 - backShare)
        back.opacity(backShare)
      }
    }
  }
}
