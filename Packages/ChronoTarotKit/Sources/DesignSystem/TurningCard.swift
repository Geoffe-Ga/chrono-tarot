import SwiftUI

/// A card at `angle` degrees through its turn: 180 shows the back, 0 the face.
///
/// SwiftUI animates `angle`, so the face replaces the back exactly when the
/// card is edge on. With Reduce Motion the angle drives a cross-fade instead.
///
/// A reversed card makes its half turn in its own plane on the same angle,
/// so it lies upside down exactly when the turn ends, and a card that starts
/// face up starts reversed. With Reduce Motion it lies reversed throughout.
struct TurningCard<Face: View, Back: View>: View, @MainActor Animatable {
  // MARK: Internal

  /// A half turn, from the back to the face, or from upright to reversed.
  nonisolated static var halfTurn: Double {
    180
  }

  var angle: Double
  let style: RevealStyle
  let isReversed: Bool
  let face: Face
  let back: Back

  var animatableData: Double {
    get { angle }
    set { angle = newValue }
  }

  var body: some View {
    turned.rotationEffect(.degrees(Self.planeRotation(angle: angle, style: style, isReversed: isReversed)))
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
      .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0))

    case .crossFade:
      let backShare = min(max(angle / (Self.edgeOn * 2), 0), 1)
      ZStack {
        face.opacity(1 - backShare)
        back.opacity(backShare)
      }
    }
  }
}
