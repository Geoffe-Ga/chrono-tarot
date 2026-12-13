import DesignSystem
import SwiftUI

/// A day's header in the Journal: its date, formatted for the locale, which
/// VoiceOver reads as a heading (A11Y-1). It wraps rather than truncates at
/// the largest text sizes (A11Y-2).
struct JournalDayHeader: View {
  /// The day's date, already formatted.
  let title: String

  var body: some View {
    Text(verbatim: title)
      .font(Typography.caption)
      .foregroundStyle(Palette.secondaryText)
      .accessibilityAddTraits(.isHeader)
      .accessibilityIdentifier("journal.day")
  }
}
