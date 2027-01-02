import Foundation
import Observation

/// Decodes a card's art and keeps it (DATA-3).
///
/// A view that turns a card over owns one, above the turn's identity, so
/// when the reveal settles and the turn starts again face up, the art the
/// turn asks for is already here: it never returns to its placeholder and is
/// not decoded twice. Asked for again at the same size, it does nothing; at a
/// new size it decodes again and keeps showing the old art meanwhile.
@MainActor
@Observable
final class CardArtLoader {
  // MARK: Lifecycle

  /// A loader that decodes with `decode`.
  init(decode: @escaping Decode) {
    self.decode = decode
  }

  /// A loader that decodes with a ``CardImageDecoder``, off the main actor.
  convenience init() {
    let decoder = CardImageDecoder()
    self.init { url, size throws(CardImageError) in
      try await decoder.decode(url, maxPixelSize: size)
    }
  }

  // MARK: Internal

  /// Decodes the art at a URL no larger than a size in pixels.
  typealias Decode = @Sendable (URL, Int) async throws(CardImageError) -> DecodedCardImage

  /// Where the art stands.
  enum Art: Equatable {
    /// It has not been decoded yet.
    case loading

    /// It decoded.
    case decoded(DecodedCardImage)

    /// It could not be decoded.
    case failed(CardImageError)
  }

  /// The art as it stands.
  private(set) var art = Art.loading

  /// Whether the art has decoded.
  var isDecoded: Bool {
    if case .decoded = art {
      return true
    }
    return false
  }

  /// Decodes the art at `url` no larger than `maxPixelSize` pixels, unless it
  /// already has at that size. A size below
  /// ``CardImageDecoder/minimumPixelSize`` means the frame is still being
  /// laid out, so nothing is decoded yet.
  func load(_ url: URL, maxPixelSize: Int) async {
    let request = Request(url: url, maxPixelSize: maxPixelSize)
    guard maxPixelSize >= CardImageDecoder.minimumPixelSize, !(request == decoded && isDecoded) else {
      return
    }

    do {
      art = try await .decoded(decode(url, maxPixelSize))
      decoded = request
    } catch {
      art = .failed(error)
    }
  }

  /// Forgets the art, so its memory is free. The next ``load(_:maxPixelSize:)``
  /// decodes it again.
  func drop() {
    art = .loading
    decoded = nil
  }

  // MARK: Private

  /// One decode asked for.
  private struct Request: Equatable {
    let url: URL
    let maxPixelSize: Int
  }

  private let decode: Decode

  /// The decode the art on show came from.
  @ObservationIgnored private var decoded: Request?
}
