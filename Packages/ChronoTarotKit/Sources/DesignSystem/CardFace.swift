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
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
  }

  // MARK: Public

  public var body: some View {
    CardArt(imageURL: imageURL)
      .cardFrame(aspectRatio: aspectRatio)
  }

  // MARK: Private

  private let imageURL: URL
  private let aspectRatio: Double
}
