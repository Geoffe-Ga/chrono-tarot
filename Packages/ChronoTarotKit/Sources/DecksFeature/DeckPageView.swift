import DeckLibrary
import DesignSystem
import SwiftUI

/// The page of a deck the wearer does not own (FR-DECK-3): its name, its
/// preview cards, what it is, and its price on a Buy button. The model
/// decides what is offered (ARCH-12), so the page follows a purchase while
/// it is open. While the deck is not owned, Restore Purchases is below (IAP-5).
///
/// It scrolls and never truncates (A11Y-2). VoiceOver reads each preview
/// card by its name.
struct DeckPageView: View {
  /// The decks' state, which holds the open page.
  let model: DecksModel

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.medium) {
        content
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Spacing.small)
    }
    .reveals(model.endingLine(on: model.openedDeckID), after: model.endings)
    .accessibilityIdentifier("deck.page")
    .task { await model.loadPage() }
  }

  /// What the page shows as the model stands.
  @ViewBuilder
  var content: some View {
    switch model.page {
    case .loading,
         nil:
      ProgressView().frame(maxWidth: .infinity)

    case .failed:
      DeckPageLine(.decksFailed, color: Palette.warning)

    case let .ready(preview, offer):
      Text(verbatim: preview.name)
        .font(Typography.heading)
        .foregroundStyle(Palette.primaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("deck.name")
      DeckPreviewCards(preview: preview)
      Text(verbatim: preview.summary)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("deck.summary")
      DeckOfferView(
        offer: offer,
        problem: model.purchaseProblem,
        canBuy: !model.isRestoring,
        buy: model.requestPurchase,
        use: { model.requestChoice(of: preview.id) },
      )
      if !offer.isOwned {
        RestoreView(model: model, identifier: "deck.restore")
      }
    }
  }
}
