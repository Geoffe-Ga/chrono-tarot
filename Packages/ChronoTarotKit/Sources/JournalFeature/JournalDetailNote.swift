import DesignSystem
import SwiftUI

/// The note in entry detail, read-only, under its heading. The note wraps
/// rather than truncates (A11Y-2), and is marked private (NFR-8, UX-6).
struct JournalDetailNote: View {
  /// The note, without the blank space around it.
  let note: String

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      JournalCopy.noteHeading
        .text
        .font(Typography.heading)
        .foregroundStyle(Palette.primaryText)
        .accessibilityAddTraits(.isHeader)
      Text(verbatim: note)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
        .fixedSize(horizontal: false, vertical: true)
        .privacySensitive()
        .accessibilityIdentifier("journal.detail.note")
    }
  }
}
