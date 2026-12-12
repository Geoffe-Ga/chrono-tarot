import DesignSystem
import SwiftUI

/// One meaning under the heading that names its orientation, then its
/// keywords.
struct ReferenceMeaningSection: View {
  /// The meaning shown.
  let meaning: ReferenceMeaning

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      meaning.heading
        .text
        .font(Typography.heading)
        .foregroundStyle(Palette.primaryText)
        .accessibilityAddTraits(.isHeader)
      Text(verbatim: meaning.text)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
      Text(verbatim: meaning.keywordLine)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .accessibilityIdentifier(meaning.identifier)
  }
}
