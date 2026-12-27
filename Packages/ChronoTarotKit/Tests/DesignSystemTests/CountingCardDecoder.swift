import Foundation
@testable import DesignSystem

/// A card decoder that counts its decodes and passes each to the real
/// decoder, or fails each one, so a test can prove when art is decoded again.
actor CountingCardDecoder {
  // MARK: Lifecycle

  /// A decoder that fails every decode with `failure`, or, if it is `nil`,
  /// decodes with the real decoder.
  init(failing failure: CardImageError? = nil) {
    self.failure = failure
  }

  // MARK: Internal

  /// How many decodes were asked for.
  private(set) var decodes = 0

  func decode(_ url: URL, maxPixelSize: Int) async throws(CardImageError) -> DecodedCardImage {
    decodes += 1
    if let failure {
      throw failure
    }

    return try await CardImageDecoder().decode(url, maxPixelSize: maxPixelSize)
  }

  // MARK: Private

  private let failure: CardImageError?
}
