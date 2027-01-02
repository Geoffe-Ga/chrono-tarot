import DesignSystem
import SwiftUI

/// Select All and Delete N Entries, side by side in a bar at the Journal's
/// foot while it is choosing, so both are in view however long the journal
/// (FR-JRN-6, re: #279).
///
/// A small watch has room for neither's words beside the other's, so the delete
/// shows a bin and the count, and VoiceOver reads its words. Select All shows
/// its words, on two lines if it must, and an icon only where a large text size
/// leaves them no room beside the count (A11Y-2).
struct JournalSelectionBar: View {
  // MARK: Internal

  let model: JournalModel

  /// What the button that chooses all does now.
  var allCopy: JournalCopy {
    model.isAllChosen ? .deselectAll : .selectAll
  }

  /// The icon that stands for ``allCopy``: a list as the button would leave it.
  var allSymbol: String {
    model.isAllChosen ? "checklist.unchecked" : "checklist.checked"
  }

  var body: some View {
    HStack(spacing: Spacing.small) {
      allControl
      deleteSelectedControl.fixedSize()
    }
    .font(Typography.caption)
    .padding(.horizontal, Spacing.small)
    // Glass buttons exist on watchOS 26, but not on the macOS that runs
    // `swift test` (DS-2).
    #if os(watchOS)
    .buttonStyle(.glass)
    .controlSize(.small)
    #endif
  }

  /// Select All, or Deselect All once every entry is chosen.
  var allControl: some View {
    Button(action: model.changeAll) { allLabel.deckLabel(on: .backdrop) }
      .disabled(!model.canChangeAll)
      .accessibilityLabel(allCopy.text)
      .accessibilityIdentifier("journal.selectAll")
  }

  /// Delete N Entries, which can be used once an entry is chosen.
  var deleteSelectedControl: some View {
    Button(role: .destructive, action: model.requestDeleteSelected) {
      HStack(spacing: Spacing.small) {
        Image(systemName: "trash")
        if !model.selection.isEmpty {
          Text(model.selection.count, format: .number)
        }
      }
      // With the style's own margins, a whole tap target wide.
      .frame(minWidth: Spacing.tapTarget - Spacing.medium)
    }
    .tint(Palette.destructive)
    .disabled(!model.canDeleteSelected)
    .accessibilityLabel(Text(verbatim: JournalCopy.deleteSelected.counting(model.selection.count)))
    .accessibilityIdentifier("journal.deleteSelected")
  }

  // MARK: Private

  @Environment(\.dynamicTypeSize) private var textSize

  @ViewBuilder
  private var allLabel: some View {
    if textSize.isAccessibilitySize {
      ViewThatFits(in: .horizontal) {
        allCopy.text
        Image(systemName: allSymbol).accessibilityLabel(allCopy.text)
      }
    } else {
      allCopy.text
    }
  }
}
