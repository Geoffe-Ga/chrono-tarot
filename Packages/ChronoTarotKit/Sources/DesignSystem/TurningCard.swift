import SwiftUI

/// A card at `angle` degrees through its turn: 180 shows the back, 0 the face.
///
/// SwiftUI animates `angle`, so the face replaces the back exactly when the
/// card is edge on. With Reduce Motion the angle drives a cross-fade instead.
struct TurningCard<Face: View, Back: View>: View, @MainActor Animatable {
  // MARK: Internal

  var angle: Double
  let style: RevealStyle
  let face: Face
  let back: Back

  var animatableData: Double {
    get { angle }
    set { angle = newValue }
  }

  var body: some View {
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

  // MARK: Private

  /// The angle at which the card is edge on to the wearer. Computed, because
  /// a generic type cannot store a static property.
  private static var edgeOn: Double {
    90
  }
}
