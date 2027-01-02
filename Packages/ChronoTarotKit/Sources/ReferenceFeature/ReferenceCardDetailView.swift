import DesignSystem
import Foundation
import SwiftUI
import TarotCore

// MARK: - ReferenceCardDetailView

/// Reference's card detail (FR-REF-3, FR-REF-4), on the detail page it
/// shares with Draw (owner ruling 4 on #27): the art, lying the way the card
/// does, beside the name and that way in words, the numeral when the deck
/// prints one, and the group's name; then both meanings, the one for the way
/// the card lies first, each under the heading that names it, with its
/// keywords as chips. Flip sits in the toolbar, over the art that extends
/// under it (docs/SPEC.md 6.3), so the first meaning is on screen as the
/// page opens (S1).
///
/// It scrolls and never truncates (A11Y-2). A tap on the art opens it at the
/// full width of the screen. The heading reads the name and the orientation.
struct ReferenceCardDetailView: View {
  // MARK: Internal

  /// The card shown.
  let detail: ReferenceCardDetail

  /// Whether the art is open at the full width of the screen.
  @Binding var isArtOpen: Bool

  /// Turns the card the other way up.
  let flip: () -> Void

  /// The card's art, lying the way the card does.
  var art: CardDetailArt {
    CardDetailArt(imageURL: detail.imageURL, aspectRatio: detail.aspectRatio, isReversed: detail.isReversed)
  }

  /// The art at the full width of the screen, read as the heading is.
  var enlargement: CardArtEnlargement {
    CardArtEnlargement(
      isOpen: $isArtOpen,
      buttonLabel: ReferenceCopy.enlargeArt.string,
      cardLabel: detail.accessibilityLabel,
    )
  }

  var body: some View {
    CardDetailPage(art: art, enlargement: enlargement) {
      heading
    } content: {
      ForEach(detail.meanings) { ReferenceMeaningSection(meaning: $0) }
    }
    .toolbar {
      // watchOS hosts a toolbar item in nested wrappers, and the outermost
      // kept Flip's first value after a flip. A new identity for each way
      // the card lies rebuilds them all, so every one reads the way it
      // lies now (re: #158).
      ToolbarItem(placement: Self.flipPlacement) { flipAction.id(detail.orientation) }
    }
    .accessibilityIdentifier("reference.detail")
  }

  // MARK: Private

  /// Where Flip sits: the toolbar's top trailing corner, across from the
  /// back button. The package's macOS test host has no such corner.
  private static var flipPlacement: ToolbarItemPlacement {
    #if os(watchOS)
    .topBarTrailing
    #else
    .automatic
    #endif
  }

  /// The heading's line: the way the card lies, which the title's label
  /// already reads, then its numeral, if it has one, and its group.
  private var headingDetails: [CardDetailHeadingDetail] {
    [CardDetailHeadingDetail(detail.orientationCopy.text, isSpoken: false)]
      + (detail.numeral.map { [CardDetailHeadingDetail(Text(verbatim: $0))] } ?? [])
      + [CardDetailHeadingDetail(Text(verbatim: detail.groupName))]
  }

  /// The card's name and the way it lies, its numeral, and its group.
  private var heading: some View {
    CardDetailHeading(details: headingDetails) {
      Text(verbatim: detail.name)
        .accessibilityLabel(Text(verbatim: detail.accessibilityLabel))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("reference.detail.title")
    }
  }

  /// Flip, labelled in words, whose value is the way the card lies now.
  private var flipAction: some View {
    Button(action: flip) {
      // The toolbar fills the button with the deck's tint.
      Label { ReferenceCopy.flip.text } icon: { Image(systemName: "arrow.up.arrow.down") }
        .deckLabel(on: .tint)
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
      NavigationStack {
        ReferenceCardDetailView(
          detail: ReferenceCardDetail(
            position: CardPosition.allCases[0],
            name: "The Fool",
            spokenName: "The Fool",
            numeral: "0",
            groupName: "Major Arcana",
            orientation: orientation,
            meanings: orientation == .upright ? [upright, reversed] : [reversed, upright],
            imageURL: URL(filePath: "/preview/cards/major.00.heic"),
            aspectRatio: 11.0 / 19.0,
          ),
          isArtOpen: .constant(false),
        ) {
          // A preview shows each orientation on its own page, and does not flip.
        }
      }
    }
  }
}
