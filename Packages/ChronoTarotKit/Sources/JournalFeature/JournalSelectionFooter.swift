import DesignSystem
import SwiftUI

/// The selection controls, as a footer under the last day rather than
/// rows, so the entries stay the list's only cells and the controls never
/// push the newest down.
///
/// The line that says a delete failed is a row, because a `List` scrolls to
/// nothing else (``SwiftUICore/View/reveals(_:after:isRow:)``). It comes
/// right under the button that asked, so the buttons below that one move
/// to a footer under the line.
struct JournalSelectionFooter: View {
  let model: JournalModel

  var body: some View {
    let controls = model.controls
    let failed = model.failedControl
    let split = failed.flatMap(controls.firstIndex).map { $0 + 1 } ?? controls.count
    Section {
      EmptyView()
    } footer: {
      stack(controls.prefix(split))
    }
    if let failed, let failure = model.failureLine(at: .control(failed)) {
      Section {
        JournalFailureLine(failure, at: .control(failed))
      } footer: {
        stack(controls.dropFirst(split))
      }
      // It does not exist on macOS, where `swift test` runs.
      #if os(watchOS)
      .listSectionSpacing(Spacing.small)
      #endif
    }
  }

  /// Select, which starts choosing.
  var selectControl: some View {
    Button(action: model.beginSelecting) { JournalCopy.select.text }
      .accessibilityIdentifier("journal.select")
  }

  /// Delete N Entries, offered once an entry is chosen.
  var deleteSelectedControl: some View {
    Button(role: .destructive, action: model.requestDeleteSelected) {
      Text(verbatim: JournalCopy.deleteSelected.counting(model.selection.count))
    }
    .tint(Palette.destructive)
    .disabled(!model.canDeleteSelected)
    .accessibilityIdentifier("journal.deleteSelected")
  }

  /// Delete All, offered while the journal holds an entry.
  var deleteAllControl: some View {
    Button(role: .destructive, action: model.requestDeleteAll) { JournalCopy.deleteAll.text }
      .tint(Palette.destructive)
      .disabled(!model.canDeleteAll)
      .accessibilityIdentifier("journal.deleteAll")
  }

  /// Done, which stops choosing.
  var selectDoneControl: some View {
    Button(action: model.endSelecting) { JournalCopy.selectDone.text }
      .accessibilityIdentifier("journal.selectDone")
  }

  /// `controls`, one under another so they reflow at every text size
  /// (A11Y-2).
  func stack(_ controls: ArraySlice<JournalControl>) -> some View {
    VStack(spacing: Spacing.small) {
      ForEach(controls, id: \.self) { button(for: $0) }
    }
  }

  /// The button `control` names.
  @ViewBuilder
  func button(for control: JournalControl) -> some View {
    switch control {
    case .select: selectControl
    case .deleteSelected: deleteSelectedControl
    case .deleteAll: deleteAllControl
    case .selectDone: selectDoneControl
    }
  }
}
