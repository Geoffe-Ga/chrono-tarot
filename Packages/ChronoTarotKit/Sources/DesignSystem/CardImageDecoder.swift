public import Foundation
import ImageIO

/// Decodes a card's art from its file at the size it is shown, off the main
/// actor (DATA-3).
///
/// The deck library only finds an image's file; decoding is the view's work.
/// ImageIO makes a thumbnail no larger than the size asked for, so a watch
/// never holds more pixels than its display shows. It is an actor so the
/// decode runs on the actor's executor, never on the caller's: a view's task
/// awaits it, and the main actor stays free while the card decodes.
public actor CardImageDecoder {
  // MARK: Lifecycle

  /// Creates a decoder.
  public init() {
    // It has no state.
  }

  // MARK: Public

  /// The smallest size, in pixels along the longer side, that a card is
  /// decoded at. Below it a frame is still being laid out.
  public static let minimumPixelSize = 16

  /// The image at `url`, scaled so its longer side is at most `maxPixelSize`
  /// pixels. A smaller image is never enlarged.
  ///
  /// - Throws: ``CardImageError/tooSmall(_:)`` if `maxPixelSize` is below
  ///   ``minimumPixelSize``, ``CardImageError/unreadable(_:)`` if the file
  ///   is missing or this process may not read it, or
  ///   ``CardImageError/undecodable(_:)`` if it can be read but holds no
  ///   image: it is empty, truncated or not an image at all.
  public func decode(_ url: URL, maxPixelSize: Int) throws(CardImageError) -> DecodedCardImage {
    guard maxPixelSize >= Self.minimumPixelSize else {
      throw .tooSmall(maxPixelSize)
    }

    // Whether the file can be read is decided here, not by ImageIO: ImageIO
    // opens a readable empty file on watchOS 26 but refuses it on 27, and
    // opens a file it may not read only to fail when it decodes. The source
    // still reads from the URL, so only the thumbnail is ever held in memory.
    guard FileManager.default.isReadableFile(atPath: url.path(percentEncoded: false)) else {
      throw .unreadable(url)
    }
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
      throw .undecodable(url)
    }

    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
      throw .undecodable(url)
    }

    return DecodedCardImage(image)
  }
}
