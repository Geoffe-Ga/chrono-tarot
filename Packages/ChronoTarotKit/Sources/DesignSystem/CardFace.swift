public import Foundation
public import SwiftUI

/// A card's art, decoded from its file at the size it is shown, off the main
/// actor (DATA-3), and framed with the card's corners.
///
/// It shows a placeholder while the art decodes, and keeps it, with an
/// emblem, if the art cannot be decoded. The view never fetches anything:
/// the art is a file in the app bundle (no networking).
///
/// A reversed card's art lies turned a half turn in its own plane, as the
/// reveal lands it, and does not move: nothing animates the turn here.
public struct CardFace: View {
  // MARK: Lifecycle

  /// The art in `imageURL`, framed at `aspectRatio` (width over height),
  /// turned a half turn when `isReversed`, as card detail shows it.
  public init(imageURL: URL, aspectRatio: Double, isReversed: Bool) {
    self.init(imageURL: imageURL, aspectRatio: aspectRatio, isReversed: isReversed, loader: nil)
  }

  /// The art in `imageURL`, turned when `isReversed`, decoded and kept by
  /// `loader` if one is given, so it outlives this view; otherwise by a
  /// loader of the view's own. With no `imageURL` the art is gone, and its
  /// placeholder carries the emblem of art that cannot be shown.
  init(imageURL: URL?, aspectRatio: Double, isReversed: Bool, loader: CardArtLoader?) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.isReversed = isReversed
    self.sharedLoader = loader
  }

  // MARK: Public

  /// Whether the art lies reversed, turned a half turn in its own plane.
  public let isReversed: Bool

  public var body: some View {
    CardArt(imageURL: imageURL, loader: sharedLoader ?? ownLoader, isUnavailable: imageURL == nil)
      .rotationEffect(.degrees(Self.planeRotation(isReversed: isReversed)))
      .cardFrame(aspectRatio: aspectRatio)
  }

  // MARK: Internal

  /// How far the art is turned in its own plane, in degrees: a half turn
  /// for a reversed card, which is where the reveal's turn leaves it, and
  /// none for an upright one.
  nonisolated static func planeRotation(isReversed: Bool) -> Double {
    isReversed ? TurningCard<EmptyView, EmptyView>.halfTurn : 0
  }

  // MARK: Private

  @State private var ownLoader = CardArtLoader()

  private let imageURL: URL?
  private let aspectRatio: Double
  private let sharedLoader: CardArtLoader?
}
