public import Foundation

/// The art a card detail page shows: which file, its shape, and which way up
/// it lies.
public struct CardDetailArt: Hashable, Sendable {
  // MARK: Lifecycle

  /// The art at `imageURL`, `aspectRatio` wide over high, lying reversed if
  /// `isReversed`.
  public init(imageURL: URL, aspectRatio: Double, isReversed: Bool) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.isReversed = isReversed
  }

  // MARK: Public

  /// The file of the card's full image.
  public let imageURL: URL

  /// The art's width over its height.
  public let aspectRatio: Double

  /// Whether the art lies reversed, turned a half turn.
  public let isReversed: Bool
}
