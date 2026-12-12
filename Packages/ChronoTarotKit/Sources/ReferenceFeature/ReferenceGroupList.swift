import DesignSystem
import SwiftUI
import TarotCore

/// The deck's groups, each with its name and count (FR-REF-1).
struct ReferenceGroupList: View {
  /// The groups, in group order.
  let groups: [ReferenceGroup]

  /// Opens a group's cards.
  let open: @MainActor (CardGroup) -> Void

  var body: some View {
    List(groups) { ReferenceGroupRow(group: $0, open: open) }
      .accessibilityIdentifier("reference.groups")
  }
}

#Preview("Groups") {
  ReferenceGroupList(groups: [
    ReferenceGroup(group: .major, name: "Major Arcana", count: 22),
    ReferenceGroup(group: .wands, name: "Wands", count: 14),
    ReferenceGroup(group: .cups, name: "Cups", count: 14),
  ]) { _ in
    // The preview opens nothing.
  }
}
