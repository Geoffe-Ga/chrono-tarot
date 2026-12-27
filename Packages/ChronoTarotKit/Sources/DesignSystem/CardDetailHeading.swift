public import SwiftUI

/// A card's heading on its detail page, beside the art: the card's title,
/// then its details (which way it lies, its numeral, its group) on one line
/// between dots, wrapping, never truncated (A11Y-2). Draw and Reference both
/// use it (owner ruling 4 on #27).
///
/// The title is set in ``Typography/cardDetailTitle``, and the details share
/// one line, so on the smallest watch the heading stays within the height
/// the art leaves and the first meaning is on screen as detail opens (S1,
/// owner ruling on #36, 2026-12-12).
///
/// VoiceOver reads the title, then the details that are spoken: a detail
/// the title's label already says, such as the way the card lies, is shown
/// and not read twice.
public struct CardDetailHeading<Title: View>: View {
  // MARK: Lifecycle

  /// A heading of `title`, which the heading sets in its font and colour,
  /// over `details`, in order.
  public init(details: [CardDetailHeadingDetail], @ViewBuilder title: () -> Title) {
    self.details = details
    self.title = title()
  }

  // MARK: Public

  public var body: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      title
        .font(Typography.cardDetailTitle)
        .foregroundStyle(Palette.primaryText)
        .fixedSize(horizontal: false, vertical: true)
      if let line = Self.line(of: details) {
        line
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityLabel(Self.spokenLine(of: details) ?? Text(verbatim: ""))
          .accessibilityHidden(Self.spokenLine(of: details) == nil)
      }
    }
  }

  // MARK: Internal

  /// `details` as one line, each after the first set off by a dot, or `nil`
  /// for none.
  static func line(of details: [CardDetailHeadingDetail]) -> Text? {
    guard let first = details.first else {
      return nil
    }

    return details.dropFirst().reduce(first.text) { line, detail in
      Text("\(line)\(Text(verbatim: Self.separator))\(detail.text)")
    }
  }

  /// What VoiceOver reads for the line: the spoken `details` alone, or `nil`
  /// if none is spoken, and the line is then hidden from it.
  static func spokenLine(of details: [CardDetailHeadingDetail]) -> Text? {
    line(of: details.filter(\.isSpoken))
  }

  // MARK: Private

  /// What sets one detail off from the next.
  private static var separator: String {
    " · "
  }

  private let details: [CardDetailHeadingDetail]
  private let title: Title
}
