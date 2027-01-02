import DesignSystem
import SwiftUI

/// The line that says a delete, the count before one, or Select All failed, which the
/// list scrolls to as its place (FR-JRN-9, UX-5). It wraps and never truncates
/// (A11Y-2).
struct JournalFailureLine: View {
  // MARK: Lifecycle

  /// The line `copy`, at `place`.
  init(_ copy: JournalCopy, at place: JournalFailurePlace) {
    self.copy = copy
    self.place = place
  }

  // MARK: Internal

  var body: some View {
    copy.text
      .font(Typography.caption)
      .foregroundStyle(Palette.warning)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("journal.deleteFailed")
      .revealed(as: place)
  }

  // MARK: Private

  private let copy: JournalCopy
  private let place: JournalFailurePlace
}
