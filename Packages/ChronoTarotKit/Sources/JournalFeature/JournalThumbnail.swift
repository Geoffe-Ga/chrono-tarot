public import Foundation

/// The art a Journal row shows: its card's thumbnail, never the full image,
/// so the list decodes no full-size art (NFR-3).
public struct JournalThumbnail: Hashable, Sendable {
  // MARK: Public

  /// The file of the card's thumbnail, `thumbs/<position>.heic`.
  public let url: URL

  /// The deck's art, width over height.
  public let aspectRatio: Double

  // MARK: Internal

  /// The proportions of the placeholder a row shows when its deck cannot be
  /// found: a tall card's, 11 by 19, so the row keeps about the height a
  /// row with art has.
  static let placeholderAspectRatio = 11.0 / 19.0
}
