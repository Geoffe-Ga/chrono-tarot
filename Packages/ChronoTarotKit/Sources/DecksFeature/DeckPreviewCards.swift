import DeckLibrary
import DesignSystem
import SwiftUI
import TarotCore

/// A deck's preview cards, two to a row, each read by VoiceOver by its name
/// (A11Y-1). It is handed a ``DeckPreview``, which holds no other card
/// (IAP-8, docs/adr/0035).
struct DeckPreviewCards: View {
  // MARK: Internal

  /// The deck's preview.
  let preview: DeckPreview

  var body: some View {
    LazyVGrid(columns: Self.columns, spacing: Spacing.medium) {
      ForEach(preview.cards, id: \.position) { card in
        if let art = preview.images.url(.card, at: card.position) {
          CardFace(imageURL: art, aspectRatio: aspectRatio, isReversed: false)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isImage)
            .accessibilityLabel(Text(verbatim: card.spokenName))
            .accessibilityIdentifier("deck.preview.\(card.position.rawValue)")
        }
      }
    }
  }

  // MARK: Private

  private static let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.medium), count: 2)

  /// The art's width over its height.
  private var aspectRatio: Double {
    Double(preview.aspectRatio.width) / Double(preview.aspectRatio.height)
  }
}
