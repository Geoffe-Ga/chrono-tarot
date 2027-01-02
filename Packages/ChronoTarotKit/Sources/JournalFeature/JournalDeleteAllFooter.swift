import DesignSystem
import SwiftUI

/// Delete All, offered while choosing, as a footer under the last day rather
/// than a row, so the entries stay the list's only cells. It is kept away from
/// Select All and Delete N Entries, which the bar at the foot holds
/// (``JournalSelectionBar``), since it takes no notice of what is chosen.
///
/// The line that says it failed is a row, because a `List` scrolls to
/// nothing else (``SwiftUICore/View/reveals(_:after:isRow:)``).
struct JournalDeleteAllFooter: View {
  let model: JournalModel

  var body: some View {
    Section {
      EmptyView()
    } footer: {
      deleteAllControl
    }
    if let failure = model.failureLine(at: .control(.deleteAll)) {
      Section {
        JournalFailureLine(failure, at: .control(.deleteAll))
      }
      // It does not exist on macOS, where `swift test` runs.
      #if os(watchOS)
      .listSectionSpacing(Spacing.small)
      #endif
    }
  }

  /// Delete All, offered while the journal holds an entry.
  var deleteAllControl: some View {
    Button(role: .destructive, action: model.requestDeleteAll) { JournalCopy.deleteAll.text }
      .tint(Palette.destructive)
      .disabled(!model.canDeleteAll)
      .accessibilityIdentifier("journal.deleteAll")
  }
}
