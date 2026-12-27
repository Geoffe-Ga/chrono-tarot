import DeckLibrary
import DesignSystem
import SwiftUI

/// One deck in the Decks list: its name, a checkmark while it is active, and
/// a line that says so when the wearer does not own it (FR-DECK-1, IAP-8).
///
/// An owned deck is a button that makes it active. One that is not owned is
/// a button that opens its page, with its preview cards and price
/// (FR-DECK-3), and a chevron says it leads on. Nothing depends on
/// colour: the active deck has its mark, which VoiceOver reads as selected,
/// and the other has its words (A11Y-4). The name wraps rather than
/// truncates, at every text size (A11Y-2).
struct DeckRow: View {
  // MARK: Internal

  /// The deck the row shows.
  let deck: CatalogDeck

  /// Makes the deck active.
  let choose: () -> Void

  /// Opens the page of a deck that is not owned.
  let open: () -> Void

  var body: some View {
    if deck.isOwned {
      Button(action: choose) { label }
        .accessibilityAddTraits(deck.isActive ? .isSelected : [])
        .accessibilityHint(deck.isActive ? Text(verbatim: "") : SettingsCopy.deckHint.text)
        .accessibilityIdentifier("decks.\(deck.id)")
    } else {
      Button(action: open) { label }
        .accessibilityHint(SettingsCopy.deckPreviewHint.text)
        .accessibilityIdentifier("decks.\(deck.id)")
    }
  }

  // MARK: Private

  private var label: some View {
    HStack(spacing: Spacing.medium) {
      VStack(alignment: .leading, spacing: Spacing.small) {
        Text(verbatim: deck.name)
          .font(Typography.body)
          .foregroundStyle(Palette.primaryText)
        if !deck.isOwned {
          SettingsCopy.deckNotOwned
            .text
            .font(Typography.caption)
            .foregroundStyle(Palette.secondaryText)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      if deck.isActive {
        mark("checkmark").foregroundStyle(Palette.primaryText)
      } else if !deck.isOwned {
        mark("chevron.forward").foregroundStyle(Palette.secondaryText)
      }
    }
  }

  private func mark(_ symbol: String) -> some View {
    Image(systemName: symbol)
      .font(Typography.body)
      .accessibilityHidden(true)
  }
}
