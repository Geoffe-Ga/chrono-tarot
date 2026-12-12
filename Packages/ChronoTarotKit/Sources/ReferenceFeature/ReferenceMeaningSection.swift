import DesignSystem
import SwiftUI

/// One meaning under the heading that names its orientation, then its
/// keywords, if it has any.
///
/// The section is one accessibility container, so its identifier names the
/// section and is not handed down to the texts inside it.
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
      if meaning.hasKeywords {
        Text(verbatim: meaning.keywordLine)
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier(meaning.identifier)
  }
}
