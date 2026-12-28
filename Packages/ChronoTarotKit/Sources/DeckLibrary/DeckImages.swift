public import Foundation
public import TarotCore

/// Where one deck's images are: each card's full image and its thumbnail,
/// found by position without another trip to the library.
///
/// It names only the images the wearer may see: every card's in a deck they
/// own, and the preview cards' in one they do not (IAP-8, docs/adr/0035).
/// Only the library makes one, so no feature can name another.
///
/// Every file it names exists: a pack missing any image is rejected when it
/// loads (docs/SPEC.md 8.5). Decoding it is the view's work (DATA-3).
public struct DeckImages: Hashable, Sendable {
  // MARK: Lifecycle

  /// The images of the cards `shown` in the pack in `directory`.
  init(directory: URL, showing shown: some Sequence<CardPosition>) {
    self.directory = directory
    self.shown = Set(shown)
  }

  // MARK: Public

  /// The file of the card's `image` at `position`: `cards/<position>.heic`
  /// or `thumbs/<position>.heic` (docs/SPEC.md 8.3), or `nil` if the wearer
  /// may not see that card.
  public func url(_ image: CardImage, at position: CardPosition) -> URL? {
    guard shown.contains(position) else {
      return nil
    }

    return directory
      .appending(path: image.directory)
      .appending(path: "\(position.rawValue).heic")
  }

  /// The same file, for a caller with nothing to show without it. `id` is the
  /// deck's identifier, which the error names.
  ///
  /// - Throws: ``DeckLibraryError/deckNotOwned(_:)`` if the wearer may not see
  ///   that card.
  public func requiredURL(
    _ image: CardImage,
    at position: CardPosition,
    inDeck id: String,
  ) throws(DeckLibraryError) -> URL {
    guard let url = url(image, at: position) else {
      throw .deckNotOwned(id)
    }

    return url
  }

  // MARK: Private

  /// The pack's directory.
  private let directory: URL

  /// The cards whose images it names.
  private let shown: Set<CardPosition>
}
