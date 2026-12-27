import DesignSystem
import SwiftUI

/// The decks the wearer does not own, below the active deck's groups
/// (FR-REF-8): each row opens that deck's preview cards. With no such deck
/// there is no section, not an empty one.
struct ReferenceLockedDecksSection: View {
  // MARK: Internal

  /// The decks, in the library's order.
  let decks: [ReferenceLockedDeck]

  /// Opens a deck's preview cards.
  let open: @MainActor (String) -> Void

  var body: some View {
    if !decks.isEmpty {
      Section {
        ForEach(decks) { deck in
          Button { open(deck.id) } label: { label(for: deck) }
            .accessibilityIdentifier(deck.identifier)
        }
      } header: {
        ReferenceCopy.lockedHeader
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("reference.locked")
      }
    }
  }

  // MARK: Private

  private func label(for deck: ReferenceLockedDeck) -> some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      Text(verbatim: deck.name)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
      Text(verbatim: deck.countLine)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}
