public import SwiftUI

/// One of a card's meanings in detail: the heading that names it, if it has
/// one, the meaning itself, never truncated (A11Y-2), and its keywords as
/// glass chips (docs/SPEC.md 6.3). Glass never touches the meaning's text
/// (DS-1).
public struct CardMeaning: View {
  // MARK: Lifecycle

  /// A meaning `text`, under `heading` if there is one, with `keywords`.
  public init(heading: Text?, text: String, keywords: [String]) {
    self.heading = heading
    self.text = text
    self.keywords = keywords
  }

  // MARK: Public

  public var body: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      if let heading {
        heading
          .font(Typography.heading)
          .foregroundStyle(Palette.primaryText)
          .accessibilityAddTraits(.isHeader)
      }
      Text(verbatim: text)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
        .fixedSize(horizontal: false, vertical: true)
      KeywordChips(keywords: keywords)
    }
  }

  // MARK: Private

  private let heading: Text?
  private let text: String
  private let keywords: [String]
}
