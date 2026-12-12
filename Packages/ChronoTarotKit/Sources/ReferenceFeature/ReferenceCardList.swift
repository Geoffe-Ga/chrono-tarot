import DesignSystem
import SwiftUI
import TarotCore

/// A group's cards, in the deck's running order (FR-REF-2).
///
/// The Digital Crown steps through them card by card (UX-4): the rows are
/// the scroll view's targets, it settles with a row aligned, and its scroll
/// position is the model's focused card. The detent plays once on the list,
/// on the model's count of steps, never on a row (UX-5, ARCH-12).
struct ReferenceCardList: View {
  /// The rows, in order.
  let rows: [ReferenceCardRow]

  /// The card in focus, which the Crown moves.
  @Binding var focus: CardPosition?

  /// How many detents have played. Each change plays one.
  let stepFeedback: Int

  /// Opens a card's detail.
  let open: @MainActor (CardPosition) -> Void

  var body: some View {
    ScrollView {
      LazyVStack(spacing: Spacing.small) {
        ForEach(rows) { ReferenceCardRowView(row: $0, open: open) }
      }
      .scrollTargetLayout()
    }
    .scrollTargetBehavior(.viewAligned)
    .scrollPosition(id: $focus, anchor: .center)
    .sensoryFeedback(Haptics.step, trigger: stepFeedback)
    .accessibilityIdentifier("reference.cards")
  }
}
