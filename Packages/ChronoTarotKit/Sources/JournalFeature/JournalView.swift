import DesignSystem
import Journal
public import SwiftUI

/// The Journal area: the saved draws, newest first, under a header for each
/// day they were drawn on (FR-JRN-1), loaded a page at a time (FR-JRN-2).
///
/// The view does not load by itself: AppShell asks the model to load
/// whenever the wearer navigates and whenever a draw is saved. The view
/// reports each row that appears, and loads the page the model then asks
/// for in a task of its own, cancelled when the view goes away (ARCH-8).
/// Entry detail, notes and deletes arrive with #39 to #41.
public struct JournalView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: JournalModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    List {
      if model.loadFailed {
        JournalCopy.loadFailed
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.warning)
      } else if model.entries.isEmpty {
        JournalCopy.empty
          .text
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("journal.empty")
      }
      ForEach(model.days) { section(for: $0) }
      // A page that fails is reported at the end, where the wearer scrolled
      // to, rather than at the top, out of sight.
      if model.pageFailed {
        JournalCopy.pageFailed
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.warning)
          .accessibilityIdentifier("journal.pageFailed")
      }
    }
    // One identifier for the page in every state, so a UI test can tell it
    // has reached the Journal whatever the journal holds.
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("journal.page")
    .task(id: model.pageRequest) { await model.loadRequestedPage() }
  }

  // MARK: Internal

  /// `day`'s section: its header, then its entries, newest first.
  func section(for day: JournalDay) -> some View {
    Section {
      ForEach(day.entries) { row(for: $0) }
    } header: {
      JournalDayHeader(title: model.title(of: day, locale: locale))
    }
  }

  /// The row of `entry`, which reports its appearing to the model.
  func row(for entry: JournalEntry) -> some View {
    JournalRow(entry: entry, thumbnail: model.thumbnail(for: entry), time: model.time(of: entry, locale: locale))
      .onAppear { model.rowAppeared(entry) }
  }

  // MARK: Private

  @Environment(\.locale) private var locale

  private let model: JournalModel
}
