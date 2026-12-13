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
///
/// Tapping a row opens its entry's detail on a navigation stack bound to the
/// model's path (ARCH-11), and the detail's page looks up its art in a task
/// of its own. Notes and deletes arrive with #40 and #41.
public struct JournalView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: JournalModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    NavigationStack(path: $model.path) {
      list
        .navigationDestination(for: JournalRoute.self) { destination(for: $0) }
    }
    .task(id: model.pageRequest) { await model.loadRequestedPage() }
  }

  // MARK: Internal

  /// The list of draws, under a header for each day.
  var list: some View {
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
  }

  /// `day`'s section: its header, then its entries, newest first.
  func section(for day: JournalDay) -> some View {
    Section {
      ForEach(day.entries) { row(for: $0) }
    } header: {
      JournalDayHeader(title: model.title(of: day, locale: locale))
    }
  }

  /// The row of `entry`, which opens its detail when tapped and reports
  /// its appearing to the model.
  func row(for entry: JournalEntry) -> some View {
    Button {
      model.open(entry)
    } label: {
      JournalRow(entry: entry, thumbnail: model.thumbnail(for: entry), time: model.time(of: entry, locale: locale))
    }
    .onAppear { model.rowAppeared(entry) }
  }

  /// The page a route pushes: an entry's detail, which looks up its art
  /// while it shows.
  @ViewBuilder
  func destination(for route: JournalRoute) -> some View {
    switch route {
    case let .entry(id):
      detailView(for: route)
        .task(id: id) { await model.findArt(forDetail: id) }
    }
  }

  /// The detail `route` shows, or `nil` for an entry neither loaded nor
  /// opened, which has no page.
  func detailView(for route: JournalRoute) -> JournalEntryDetailView? {
    switch route {
    case let .entry(id):
      model.detail(for: id, locale: locale).map { JournalEntryDetailView(detail: $0) }
    }
  }

  // MARK: Private

  @Environment(\.locale) private var locale

  @Bindable private var model: JournalModel
}
