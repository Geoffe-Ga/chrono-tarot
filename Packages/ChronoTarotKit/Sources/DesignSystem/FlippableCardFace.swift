public import Foundation
public import SwiftUI

// MARK: - FlippableCardFace

/// A card's art that the wearer can flip between upright and reversed, as
/// Reference's card detail does (FR-REF-4).
///
/// When `isReversed` changes, the framed card turns a half turn in its own
/// plane over ``Motion/flip``. With Reduce Motion on, nothing turns: the
/// reversed art fades in over the upright, or out of it (UX-2). In Always On
/// it lies the other way at once (UX-6).
///
/// The art is decoded once, by a loader this view owns, and both layers show
/// that one decode: a flip never decodes again or shows the placeholder. The
/// art is hidden from VoiceOver; the view around it names the orientation.
public struct FlippableCardFace: View {
  // MARK: Lifecycle

  /// The art in `imageURL`, framed at `aspectRatio` (width over height),
  /// lying a half turn round when `isReversed`.
  public init(imageURL: URL, aspectRatio: Double, isReversed: Bool) {
    self.init(art: CardDetailArt(imageURL: imageURL, aspectRatio: aspectRatio, isReversed: isReversed))
  }

  /// The face of `art`: its image, or its placeholder when it has none,
  /// which VoiceOver reads as the art's unavailable label if it has one.
  init(art: CardDetailArt) {
    self.imageURL = art.imageURL
    self.aspectRatio = art.aspectRatio
    self.isReversed = art.isReversed
    self.tint = art.tint
    self.unavailableLabel = art.unavailableLabel
  }

  // MARK: Public

  /// Whether the art lies reversed.
  public let isReversed: Bool

  public var body: some View {
    let style = RevealStyle(reduceMotion: reduceMotion)
    let layers = Self.layers(isReversed: isReversed, style: style)
    ZStack {
      CardArt(imageURL: imageURL, loader: art, tint: tint, isUnavailable: unavailableLabel != nil)
        .cardFrame(aspectRatio: aspectRatio)
        .rotationEffect(.degrees(layers.turn))
        .opacity(layers.turning)
      CardArt(imageURL: imageURL, loader: art, decodes: false, tint: tint, isUnavailable: unavailableLabel != nil)
        .cardFrame(aspectRatio: aspectRatio)
        .rotationEffect(.degrees(TurningCard<EmptyView, EmptyView>.halfTurn))
        .opacity(layers.reversed)
    }
    .animation(Motion.animation(forFlip: style, isLuminanceReduced: isLuminanceReduced), value: isReversed)
    .modifier(UnavailableArtLabel(label: unavailableLabel))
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

  /// The file of the art, or `nil` for a placeholder.
  let imageURL: URL?

  /// The deck's colours, which fill the placeholder.
  let tint: [DeckTint]

  /// What VoiceOver reads for art that is gone, or `nil` when the art is
  /// hidden from it.
  let unavailableLabel: String?

  /// How the layers lie for a card that is reversed or not, in `style`:
  /// with motion the turning layer alone shows, turned a half turn when
  /// reversed; with Reduce Motion nothing turns, and the reversed layer
  /// shows in place of the turning one.
  nonisolated static func layers(isReversed: Bool, style: RevealStyle) -> Layers {
    switch style {
    case .turnOver:
      Layers(turn: isReversed ? TurningCard<EmptyView, EmptyView>.halfTurn : 0, turning: 1, reversed: 0)

    case .crossFade:
      Layers(turn: 0, turning: isReversed ? 0 : 1, reversed: isReversed ? 1 : 0)
    }
  }

  // MARK: Private

  @State private var art = CardArtLoader()
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  private let aspectRatio: Double
}
