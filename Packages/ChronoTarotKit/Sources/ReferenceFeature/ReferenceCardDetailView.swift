import DesignSystem
import Foundation
import SwiftUI
import TarotCore

/// Reference's card detail (FR-REF-3): the art, upright and still, then the
/// name, the numeral when the deck prints one, the group's name, and both
/// meanings, upright first, each under the heading that names it.
///
/// It scrolls and never truncates (A11Y-2). The art is hidden from
/// VoiceOver; the heading reads the name. #33 adds the flip, and #36 shares
/// one detail view with Draw.
struct ReferenceCardDetailView: View {
  // MARK: Internal

  /// The card shown.
  let detail: ReferenceCardDetail

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.medium) {
        CardFace(imageURL: detail.imageURL, aspectRatio: detail.aspectRatio, isReversed: false)
          .frame(maxWidth: .infinity)
        heading
        ForEach(detail.meanings) { ReferenceMeaningSection(meaning: $0) }
      }
      .padding(Spacing.small)
    }
    .accessibilityIdentifier("reference.detail")
  }

  // MARK: Private

  /// The card's name, its numeral, and its group.
  private var heading: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      Text(verbatim: detail.name)
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.primaryText)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("reference.detail.title")
      if let numeral = detail.numeral {
        Text(verbatim: numeral)
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("reference.detail.numeral")
      }
      Text(verbatim: detail.groupName)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
        .accessibilityIdentifier("reference.detail.group")
    }
  }
}

#Preview("Card detail") {
  ReferenceCardDetailView(detail: ReferenceCardDetail(
    position: CardPosition.allCases[0],
    name: "The Fool",
    numeral: "0",
    groupName: "Major Arcana",
    meanings: [
      ReferenceMeaning(orientation: .upright, text: "A first step, freely taken.", keywords: ["beginnings", "trust"]),
      ReferenceMeaning(orientation: .reversed, text: "A step taken without looking.", keywords: ["haste", "risk"]),
    ],
    imageURL: URL(filePath: "/preview/cards/major.00.heic"),
    aspectRatio: 11.0 / 19.0,
  ))
}
