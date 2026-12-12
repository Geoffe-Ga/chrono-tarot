public import Foundation
public import TarotCore

/// Where one deck's images are: each card's full image and its thumbnail,
/// found by position without another trip to the library.
///
/// Every file it names exists: a pack missing any image is rejected when it
/// loads (docs/SPEC.md 8.5). Decoding it is the view's work (DATA-3).
public struct DeckImages: Hashable, Sendable {
  // MARK: Lifecycle

  /// The images of the pack in `directory`.
  init(directory: URL) {
    self.directory = directory
  }

  // MARK: Public

  /// The file of the card's `image` at `position`: `cards/<position>.heic`
  /// or `thumbs/<position>.heic` (docs/SPEC.md 8.3).
  public func url(_ image: CardImage, at position: CardPosition) -> URL {
    directory
      .appending(path: image.directory)
      .appending(path: "\(position.rawValue).heic")
  }

  // MARK: Private

  /// The pack's directory.
  private let directory: URL
}
