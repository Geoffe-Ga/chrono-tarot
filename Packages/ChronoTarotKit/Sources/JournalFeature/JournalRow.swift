import DesignSystem
import Journal
import SwiftUI

/// One saved draw in the list.
struct JournalRow: View {
  let entry: JournalEntry

  var body: some View {
    Text(verbatim: entry.cardTitle)
      .font(Typography.body)
      .foregroundStyle(Palette.primaryText)
      .accessibilityIdentifier("journal.entry")
  }
}
