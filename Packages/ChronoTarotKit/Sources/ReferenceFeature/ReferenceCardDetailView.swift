import DesignSystem
import Foundation
import SwiftUI
import TarotCore

// MARK: - ReferenceCardDetailView

/// Reference's card detail (FR-REF-3, FR-REF-4): the art, lying the way the
/// card does, then the name and that way in words, the numeral when the deck
/// prints one, the group's name, the Flip control, and both meanings, the one
/// for the way the card lies first, each under the heading that names it.
///
/// It scrolls and never truncates (A11Y-2). The art is hidden from
/// VoiceOver; the heading reads the name and the orientation. #36 shares one
/// detail view with Draw.
struct ReferenceCardDetailView: View {
  // MARK: Internal

  /// The card shown.
  let detail: ReferenceCardDetail

  /// Turns the card the other way up.
  let flip: () -> Void

  /// The card's art, turned a half turn when reversed. It animates the flip
  /// itself, with the flip's motion token, or cross-fades with Reduce Motion.
  var face: FlippableCardFace {
    FlippableCardFace(imageURL: detail.imageURL, aspectRatio: detail.aspectRatio, isReversed: detail.isReversed)
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.medium) {
        face
          .frame(maxWidth: .infinity)
        heading
        flipAction
        ForEach(detail.meanings) { ReferenceMeaningSection(meaning: $0) }
      }
      .padding(Spacing.small)
    }
    .accessibilityIdentifier("reference.detail")
  }

  // MARK: Private

  /// The card's name and the way it lies, its numeral, and its group.
  private var heading: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      Text(verbatim: detail.name)
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.primaryText)
        .accessibilityLabel(Text(verbatim: detail.accessibilityLabel))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("reference.detail.title")
      // The heading's label already reads the way the card lies.
      detail.orientationCopy
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
        .accessibilityHidden(true)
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

  /// Flip, labelled in words, whose value is the way the card lies now.
  private var flipAction: some View {
    Button(action: flip) {
      Label { ReferenceCopy.flip.text } icon: { Image(systemName: "arrow.up.arrow.down") }
    }
    .accessibilityValue(detail.orientationCopy.text)
    .accessibilityHint(ReferenceCopy.flipHint.text)
    .accessibilityIdentifier("reference.detail.flip")
  }
}

#Preview("Card detail, upright and reversed") {
  let upright = ReferenceMeaning(orientation: .upright, text: "A first step, freely taken.", keywords: ["beginnings"])
  let reversed = ReferenceMeaning(orientation: .reversed, text: "A step taken without looking.", keywords: ["haste"])
  TabView {
    ForEach(Orientation.allCases, id: \.self) { orientation in
      ReferenceCardDetailView(
        detail: ReferenceCardDetail(
          position: CardPosition.allCases[0],
          name: "The Fool",
          numeral: "0",
          groupName: "Major Arcana",
          orientation: orientation,
          meanings: orientation == .upright ? [upright, reversed] : [reversed, upright],
          imageURL: URL(filePath: "/preview/cards/major.00.heic"),
          aspectRatio: 11.0 / 19.0,
        ),
      ) {
        // A preview shows each orientation on its own page, and does not flip.
      }
    }
  }
}
