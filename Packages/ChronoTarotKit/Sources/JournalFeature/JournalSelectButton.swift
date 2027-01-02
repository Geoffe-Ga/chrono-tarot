import DesignSystem
import SwiftUI

/// Select, in the Journal's toolbar, level with the clock, so it is in view as
/// the Journal opens, however long the journal (re: #279). While choosing it is
/// Done, in the same place.
struct JournalSelectButton: View {
  let model: JournalModel

  var body: some View {
    if model.isSelecting {
      Button(action: model.endSelecting) { label(.selectDone) }
        .accessibilityIdentifier("journal.selectDone")
    } else {
      Button(action: model.beginSelecting) { label(.select) }
        .accessibilityIdentifier("journal.select")
    }
  }

  func label(_ copy: JournalCopy) -> some View {
    copy.text.deckLabel(on: .tint)
  }
}
