public import Foundation
public import SwiftUI

/// A card's art, decoded from its file at the size it is shown, off the main
/// actor (DATA-3), and framed with the card's corners.
///
/// It shows a placeholder while the art decodes, and keeps it, with an
/// emblem, if the art cannot be decoded. The view never fetches anything:
/// the art is a file in the app bundle (no networking).
public struct CardFace: View {
  // MARK: Lifecycle

  /// The art in `imageURL`, framed at `aspectRatio` (width over height).
  public init(imageURL: URL, aspectRatio: Double) {
    self.init(imageURL: imageURL, aspectRatio: aspectRatio, loader: nil)
  }

  /// The art in `imageURL`, decoded and kept by `loader` if one is given, so
  /// it outlives this view; otherwise by a loader of the view's own.
  init(imageURL: URL, aspectRatio: Double, loader: CardArtLoader?) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.sharedLoader = loader
  }

  // MARK: Public

  public var body: some View {
    CardArt(imageURL: imageURL, loader: sharedLoader ?? ownLoader)
      .cardFrame(aspectRatio: aspectRatio)
  }

  // MARK: Private

  @State private var ownLoader = CardArtLoader()

  private let imageURL: URL
  private let aspectRatio: Double
  private let sharedLoader: CardArtLoader?
}
