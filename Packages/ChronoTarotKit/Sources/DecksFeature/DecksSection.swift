import DeckLibrary
import DesignSystem
import SwiftUI

/// The Decks part of Settings: every deck, the owned ones first, with the
/// active one marked (FR-DECK-1, FR-DECK-2), or a line that says they could
/// not be read. Before the first read it is its heading and the button that
/// restores purchases, which is there however the read ends (IAP-5).
struct DecksSection: View {
  /// The list's state.
  let model: DecksModel

  var body: some View {
    Section {
      if model.status == .failed {
        SettingsCopy.decksFailed
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.warning)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("decks.failed")
      }
      ForEach(model.decks) { deck in
        DeckRow(deck: deck) { model.requestChoice(of: deck.id) } open: { model.open(deck.id) }
      }
      RestoreView(model: model, identifier: "decks.restore")
    } header: {
      SettingsCopy.decksTitle
        .text
        .font(Typography.heading)
        .accessibilityAddTraits(.isHeader)
    }
  }
}
