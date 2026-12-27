public import Foundation

/// The art a card detail page shows: which file, its shape, which way up it
/// lies, and what fills its place when there is no art to show.
public struct CardDetailArt: Hashable, Sendable {
  // MARK: Lifecycle

  /// The art at `imageURL`, `aspectRatio` wide over high, lying reversed if
  /// `isReversed`. While it decodes, or if it cannot be decoded, a
  /// placeholder in `tint`'s gradient fills its place, or in the neutral
  /// placeholder colour when `tint` is empty. If it cannot be decoded,
  /// VoiceOver reads the placeholder as `unavailableLabel`, when there is
  /// one; art that decodes stays decorative.
  public init(
    imageURL: URL,
    aspectRatio: Double,
    isReversed: Bool,
    tint: [DeckTint] = [],
    unavailableLabel: String? = nil,
  ) {
    self.init(
      file: imageURL,
      aspectRatio: aspectRatio,
      isReversed: isReversed,
      tint: tint,
      unavailableLabel: unavailableLabel,
    )
  }

  private init(
    file imageURL: URL?,
    aspectRatio: Double,
    isReversed: Bool,
    tint: [DeckTint],
    unavailableLabel: String?,
  ) {
    self.imageURL = imageURL
    self.aspectRatio = aspectRatio
    self.isReversed = isReversed
    self.tint = tint
    self.unavailableLabel = unavailableLabel
  }

  // MARK: Public

  /// The file of the card's full image, or `nil` when there is no art to
  /// show.
  public let imageURL: URL?

  /// The art's width over its height.
  public let aspectRatio: Double

  /// Whether the art lies reversed, turned a half turn.
  public let isReversed: Bool

  /// The colours of the placeholder's gradient, top to bottom; empty for
  /// the neutral placeholder colour.
  public let tint: [DeckTint]

  /// What VoiceOver reads for a placeholder that stands for art that is
  /// gone: art with no file, or a file that cannot be decoded. `nil` keeps
  /// the art, and its placeholder, decorative.
  public let unavailableLabel: String?

  /// No art, only a placeholder `aspectRatio` wide over high, lying
  /// reversed if `isReversed`, in `tint`'s gradient or the neutral
  /// placeholder colour.
  ///
  /// With an `unavailableLabel` the art is gone: the placeholder carries the
  /// emblem of art that cannot be shown, and VoiceOver reads the label.
  /// Without one it is plain and decorative, as while the art is still
  /// being found.
  public static func placeholder(
    aspectRatio: Double,
    isReversed: Bool,
    tint: [DeckTint],
    unavailableLabel: String?,
  ) -> Self {
    Self(
      file: nil,
      aspectRatio: aspectRatio,
      isReversed: isReversed,
      tint: tint,
      unavailableLabel: unavailableLabel,
    )
  }

  /// The same art, read by VoiceOver as `label` if it is gone: if it has no
  /// file, or its file cannot be decoded.
  public func readingGone(as label: String) -> Self {
    Self(file: imageURL, aspectRatio: aspectRatio, isReversed: isReversed, tint: tint, unavailableLabel: label)
  }
}
