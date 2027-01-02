import SwiftUI

/// A card's art at the full width of the screen, lying as it does on the
/// detail page that opened it. A tall card is higher than every watch at that
/// width, so it scrolls, by finger and by the Digital Crown, which the sheet
/// it is in takes while it is open. The sheet's own close button goes back.
///
/// It decodes the art again at this size, in a loader of its own, and drops
/// it as it closes, so the larger image is held only while it is looked at
/// (NFR-3).
struct FullWidthCard: View {
  // MARK: Lifecycle

  /// The art of `art`, which VoiceOver reads as `label`.
  init(art: CardDetailArt, label: String) {
    self.art = art
    self.label = label
  }

  // MARK: Internal

  let art: CardDetailArt
  let label: String

  var body: some View {
    ScrollView { card }
      // From edge to edge, past the margins the system keeps at the sides.
      .ignoresSafeArea(edges: .horizontal)
      .modifier(TopScrollEdge())
      .onDisappear { loader.drop() }
  }

  /// The card, as wide as it is offered, and as high as that makes it.
  var card: some View {
    CardArt(imageURL: art.imageURL, loader: loader, tint: art.tint, isUnavailable: art.unavailableLabel != nil)
      .cardFrame(aspectRatio: art.aspectRatio)
      .rotationEffect(.degrees(Self.turn(isReversed: art.isReversed)))
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: label))
      .accessibilityAddTraits(.isImage)
      .accessibilityIdentifier("card.fullWidth")
  }

  /// How far the art is turned in its own plane, in degrees: a half turn for
  /// a reversed card.
  nonisolated static func turn(isReversed: Bool) -> Double {
    isReversed ? TurningCard<EmptyView, EmptyView>.halfTurn : 0
  }

  // MARK: Private

  @State private var loader = CardArtLoader()
}

#Preview("Full width, reversed, its art gone") {
  FullWidthCard(
    art: CardDetailArt(
      imageURL: URL(filePath: "/preview/cards/major.00.heic"),
      aspectRatio: 11.0 / 19.0,
      isReversed: true,
    ),
    label: "The Fool, Reversed",
  )
}
