public import CoreGraphics

/// A card's art, decoded and ready to draw.
public struct DecodedCardImage: Equatable, Sendable {
  // MARK: Lifecycle

  init(_ image: CGImage) {
    self.cgImage = image
  }

  // MARK: Public

  /// The decoded pixels.
  public let cgImage: CGImage

  /// The width in pixels.
  public var pixelWidth: Int {
    cgImage.width
  }

  /// The height in pixels.
  public var pixelHeight: Int {
    cgImage.height
  }
}
