public import Foundation
public import SwiftUI

/// A card's art that the wearer can flip between upright and reversed, as
/// Reference's card detail does (FR-REF-4).
///
/// When `isReversed` changes, the framed card turns a half turn in its own
/// plane over ``Motion/flip``, made smaller as it turns so that it never
/// overflows the frame it lies in upright (``FittedTurn``). With Reduce
/// Motion on, nothing turns: the reversed art fades in over the upright, or
/// out of it, and the upright never fades, so the card does not dim midway
/// (UX-2). In Always On it lies the other way at once (UX-6).
///
/// The art is decoded once, by a loader this view owns, and both layers show
/// that one decode: a flip never decodes again or shows the placeholder. The
/// art is hidden from VoiceOver; the view around it names the orientation.
public struct FlippableCardFace: View {
  // MARK: Lifecycle

  /// The art in `imageURL`, framed at `aspectRatio` (width over height),
  /// lying a half turn round when `isReversed`.
  public init(imageURL: URL, aspectRatio: Double, isReversed: Bool) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.isReversed = isReversed
  }

  // MARK: Public

  /// Whether the art lies reversed.
  public let isReversed: Bool

  public var body: some View {
    let style = RevealStyle(reduceMotion: reduceMotion)
    let layers = Self.layers(isReversed: isReversed, style: style)
    ZStack {
      CardArt(imageURL: imageURL, loader: art)
        .cardFrame(aspectRatio: aspectRatio)
        .modifier(FittedTurn(degrees: layers.turn, aspectRatio: aspectRatio))
        .opacity(layers.turning)
      CardArt(imageURL: imageURL, loader: art, decodes: false)
        .cardFrame(aspectRatio: aspectRatio)
        .rotationEffect(.degrees(TurningCard<EmptyView, EmptyView>.halfTurn))
        .opacity(layers.reversed)
    }
    .animation(Motion.animation(forFlip: style, isLuminanceReduced: isLuminanceReduced), value: isReversed)
  }

  // MARK: Internal

  /// How the two layers of art lie: the turning layer, which decodes the
  /// art, and the reversed layer, which lies a half turn round throughout
  /// and only fades in with Reduce Motion.
  struct Layers: Equatable {
    /// How far the turning layer is turned in its own plane, in degrees.
    let turn: Double

    /// The turning layer's opacity.
    let turning: Double

    /// The reversed layer's opacity.
    let reversed: Double
  }

  /// How the layers lie for a card that is reversed or not, in `style`:
  /// with motion the turning layer alone shows, turned a half turn when
  /// reversed; with Reduce Motion nothing turns, and the reversed layer
  /// shows over the turning one, which stays opaque beneath it so the fade
  /// never lets the black behind show through.
  nonisolated static func layers(isReversed: Bool, style: RevealStyle) -> Layers {
    switch style {
    case .turnOver:
      Layers(turn: isReversed ? TurningCard<EmptyView, EmptyView>.halfTurn : 0, turning: 1, reversed: 0)

    case .crossFade:
      Layers(turn: 0, turning: 1, reversed: isReversed ? 1 : 0)
    }
  }

  // MARK: Private

  @State private var art = CardArtLoader()
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  private let imageURL: URL
  private let aspectRatio: Double
}
