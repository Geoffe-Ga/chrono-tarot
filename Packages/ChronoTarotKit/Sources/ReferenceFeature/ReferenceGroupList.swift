import SwiftUI
import TarotCore

/// Reference's first page: the cards last viewed, when there are any
/// (FR-REF-6), then the deck's groups, each with its name and count
/// (FR-REF-1).
struct ReferenceGroupList: View {
  /// The cards last viewed, most recent first.
  let recents: [ReferenceCardRow]

  /// The groups, in group order.
  let groups: [ReferenceGroup]

  /// Opens a card's detail.
  let openCard: @MainActor (CardPosition) -> Void

  /// Opens a group's cards.
  let openGroup: @MainActor (CardGroup) -> Void

  var body: some View {
    List {
      ReferenceRecentsSection(rows: recents, open: openCard)
      ForEach(groups) { ReferenceGroupRow(group: $0, open: openGroup) }
    }
    .accessibilityIdentifier("reference.groups")
  }
}

#Preview("Groups") {
  ReferenceGroupList(
    recents: [],
    groups: [
      ReferenceGroup(group: .major, name: "Major Arcana", count: 22),
      ReferenceGroup(group: .wands, name: "Wands", count: 14),
      ReferenceGroup(group: .cups, name: "Cups", count: 14),
    ],
    openCard: { _ in
      // The preview opens nothing.
    },
    openGroup: { _ in
      // The preview opens nothing.
    },
  )
}
