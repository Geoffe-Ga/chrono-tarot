public import Foundation

/// Why a card's art could not be decoded (ARCH-9). The card view shows a
/// placeholder in its place.
public enum CardImageError: Error, Hashable {
  /// The file at this URL could not be read.
  case unreadable(URL)

  /// The file at this URL holds no image ImageIO can decode.
  case undecodable(URL)

  /// The size asked for, in pixels, is below
  /// ``CardImageDecoder/minimumPixelSize``: too small to show a card, and
  /// at zero or below ImageIO would ignore the bound altogether.
  case tooSmall(Int)
}
