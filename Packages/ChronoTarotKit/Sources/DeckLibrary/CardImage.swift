/// Which of a card's two images to find (docs/SPEC.md 8.3).
public enum CardImage: Hashable, Sendable {
  /// The full card, `cards/<position>.heic`.
  case card

  /// The list thumbnail, `thumbs/<position>.heic`.
  case thumbnail

  // MARK: Internal

  /// The image's directory within a pack.
  var directory: String {
    switch self {
    case .card: "cards"
    case .thumbnail: "thumbs"
    }
  }
}
