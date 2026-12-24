public import Foundation

/// Why a card's art could not be decoded (ARCH-9). The card view shows a
/// placeholder in its place.
public enum CardImageError: Error, Hashable {
  /// The file at this URL could not be read: it is missing, or this process
  /// may not read it.
  case unreadable(URL)

  /// The file at this URL can be read but holds no image ImageIO can
  /// decode: it is empty, truncated or not an image at all. This is so
  /// whether ImageIO refuses to open the file or opens it and fails to
  /// decode it, which differs between OS versions (#203).
  case undecodable(URL)

  /// The size asked for, in pixels, is below
  /// ``CardImageDecoder/minimumPixelSize``: too small to show a card, and
  /// at zero or below ImageIO would ignore the bound altogether.
  case tooSmall(Int)
}
