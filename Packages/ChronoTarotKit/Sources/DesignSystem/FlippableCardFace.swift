public import Foundation
public import SwiftUI

// MARK: - FlippableCardFace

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
/// view around it names the orientation, so the art is hidden from VoiceOver
/// unless a tap opens it, and it is then a button. Only art on show opens: a
/// placeholder, for art on its way or gone, takes no tap.
public struct FlippableCardFace: View {
  // MARK: Lifecycle

  /// The art in `imageURL`, framed at `aspectRatio` (width over height),
  /// lying a half turn round when `isReversed`.
  public init(imageURL: URL, aspectRatio: Double, isReversed: Bool) {
    self.init(art: CardDetailArt(imageURL: imageURL, aspectRatio: aspectRatio, isReversed: isReversed))
  }

  /// The face of `art`: its image, or its placeholder when it has none,
  /// which VoiceOver reads as the art's unavailable label if it has one. A
  /// tap on the image does what `opening` says, or nothing without one.
  init(art: CardDetailArt, opening: ArtOpening? = nil) {
    self.opening = opening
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
    let opens = Self.opens(opening, art: art.art)
    // A button whether or not it opens, so the art keeps its identity.
    Button { opens?.open() } label: {
      ZStack {
        CardArt(imageURL: imageURL, loader: art, tint: tint, isUnavailable: unavailableLabel != nil)
          .cardFrame(aspectRatio: aspectRatio)
          .modifier(FittedTurn(degrees: layers.turn, aspectRatio: aspectRatio))
        CardArt(imageURL: imageURL, loader: art, decodes: false, tint: tint, isUnavailable: unavailableLabel != nil)
          .cardFrame(aspectRatio: aspectRatio)
          .rotationEffect(.degrees(TurningCard<EmptyView, EmptyView>.halfTurn))
          .opacity(layers.reversed)
      }
      .animation(Motion.animation(forFlip: style, isLuminanceReduced: isLuminanceReduced), value: isReversed)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .allowsHitTesting(opens != nil)
    .modifier(CardArtSpeech(
      opening: opens,
      goneLabel: Self.spokenLabel(unavailableLabel, imageURL: imageURL, art: art.art),
    ))
  }

  // MARK: Internal

  /// How the two layers of art lie: the turning layer, which decodes the
  /// art and never fades, and the reversed layer, which lies a half turn
  /// round throughout and only fades in, over the turning layer, with Reduce
  /// Motion. The turning layer stays opaque beneath it, so the fade never
  /// lets the black behind show through and the card does not dim midway.
  struct Layers: Equatable {
    /// How far the turning layer is turned in its own plane, in degrees.
    let turn: Double

    /// The reversed layer's opacity.
    let reversed: Double
  }

  /// The file of the art, or `nil` for a placeholder.
  let imageURL: URL?

  /// The deck's colours, which fill the placeholder.
  let tint: [DeckTint]

  /// What VoiceOver reads for art that is gone, or `nil` when the art is
  /// always hidden from it.
  let unavailableLabel: String?

  /// What a tap on the art does, or `nil` for nothing.
  let opening: ArtOpening?

  /// What a tap does as `art` stands: `opening` once the art is on show, and
  /// nothing for a placeholder.
  nonisolated static func opens(_ opening: ArtOpening?, art: CardArtLoader.Art) -> ArtOpening? {
    guard case .decoded = art else {
      return nil
    }

    return opening
  }

  /// What VoiceOver reads for the face: `label` when the art is gone,
  /// because it has no file or its file could not be decoded, and nothing
  /// while it is on its way or once it decodes, when it is decorative.
  nonisolated static func spokenLabel(_ label: String?, imageURL: URL?, art: CardArtLoader.Art) -> String? {
    guard imageURL != nil else {
      return label
    }

    if case .failed = art {
      return label
    }
    return nil
  }

  /// How the layers lie for a card that is reversed or not, in `style`:
  /// with motion the turning layer alone shows, turned a half turn when
  /// reversed; with Reduce Motion nothing turns, and the reversed layer
  /// shows over the turning one.
  nonisolated static func layers(isReversed: Bool, style: RevealStyle) -> Layers {
    switch style {
    case .turnOver:
      Layers(turn: isReversed ? TurningCard<EmptyView, EmptyView>.halfTurn : 0, reversed: 0)

    case .crossFade:
      Layers(turn: 0, reversed: isReversed ? 1 : 0)
    }
  }

  // MARK: Private

  @State private var art = CardArtLoader()
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  private let aspectRatio: Double
}
