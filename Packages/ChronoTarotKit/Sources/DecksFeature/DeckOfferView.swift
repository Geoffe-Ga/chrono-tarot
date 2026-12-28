import DesignSystem
import SwiftUI

/// What a deck's page offers: the price on a Buy button while the deck is
/// not owned, and once it is, the button that makes it the deck in use
/// (FR-DECK-2, FR-DECK-3). Every state says itself in words (A11Y-4).
struct DeckOfferView: View {
  // MARK: Internal

  /// What is offered.
  let offer: DeckOffer

  /// What went wrong with the last purchase, if anything did.
  let problem: PurchaseProblem?

  /// Whether a deck for sale can be bought now: not while purchases are being
  /// restored.
  let canBuy: Bool

  /// Buys the deck.
  let buy: @MainActor () -> Void

  /// Makes the deck active.
  let use: @MainActor () -> Void

  var body: some View {
    switch offer {
    case .findingPrice:
      DeckPageLine(.priceFinding)
      buyButton(SettingsCopy.buyWithoutPrice.string, isEnabled: false)

    case .noPrice:
      DeckPageLine(.priceUnavailable, color: Palette.warning)
      buyButton(SettingsCopy.buyWithoutPrice.string, isEnabled: false)

    case let .forSale(price):
      if let problem {
        DeckPageLine(problem.copy, color: Palette.warning)
      }
      buyButton(Self.buyTitle(price: price, format: SettingsCopy.buy.string), isEnabled: canBuy)

    case .buying:
      buyButton(SettingsCopy.buying.string, isEnabled: false)

    case .waitingForApproval:
      DeckPageLine(.waitingForApproval)

    case .owned:
      DeckPageLine(.deckOwned)
      Button(action: use) { title(SettingsCopy.useDeck.string).deckLabel(on: .backdrop) }
        .accessibilityHint(SettingsCopy.deckHint.text)
        .accessibilityIdentifier("deck.use")
        .frame(maxWidth: .infinity)

    case .inUse:
      DeckPageLine(.deckInUse)
    }
  }

  /// The Buy button's title laid out by `format`, whose one placeholder
  /// takes the price as the store wrote it.
  static func buyTitle(price: String, format: String) -> String {
    String(format: format, price)
  }

  // MARK: Private

  private func buyButton(_ text: String, isEnabled: Bool) -> some View {
    Button(action: buy) { title(text).deckLabel(on: .tint) }
      .disabled(!isEnabled)
      .accessibilityIdentifier("deck.buy")
      // Glass buttons exist on watchOS 26, but not on the macOS that runs
      // `swift test` (DS-2).
      #if os(watchOS)
      .buttonStyle(.glassProminent)
      #endif
      .frame(maxWidth: .infinity)
  }

  private func title(_ text: String) -> some View {
    Text(verbatim: text)
      .font(Typography.body)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity)
  }
}

#Preview("Every offer") {
  ScrollView {
    VStack {
      ForEach(
        [DeckOffer.findingPrice, .noPrice, .forSale(price: "0.00"), .buying, .waitingForApproval, .owned, .inUse],
        id: \.self,
      ) { offer in
        DeckOfferView(offer: offer, problem: .failed, canBuy: true) {
          // The preview buys nothing.
        } use: {
          // The preview changes no deck.
        }
      }
    }
  }
}
