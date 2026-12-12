import DesignSystem
import SwiftUI
import TarotCore

/// A group's cards, in the deck's running order (FR-REF-2).
struct ReferenceCardList: View {
  /// The rows, in order.
  let rows: [ReferenceCardRow]

  /// Opens a card's detail.
  let open: @MainActor (CardPosition) -> Void

  var body: some View {
    List(rows) { ReferenceCardRowView(row: $0, open: open) }
  }
}
