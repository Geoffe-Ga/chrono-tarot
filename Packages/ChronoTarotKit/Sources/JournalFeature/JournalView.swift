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
/// of its own. Detail opens the note editor as a sheet, bound to the
/// model's editor (FR-JRN-4).
///
/// A row deletes by swipe, or by VoiceOver's Delete action (FR-JRN-5).
/// Select chooses entries to delete together, or all of them, after a
/// confirmation bound to the model's (FR-JRN-6, FR-JRN-7). Each delete runs
/// in a task of the view's own, keyed on the model's write number (ARCH-8).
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
    // Again inside the sheet's presenter, so the tint can be cleared outside
    // it and the close button stay the system's (docs/adr/0040).
    .deckLook(look)
    .task(id: model.pageRequest) { await model.loadRequestedPage() }
    .task(id: model.writeNumber) { await model.completeWrite() }
    .sheet(item: $model.noteEditor) { NoteEditorScreen(model: $0).deckLook(look).sheetGround(look) }
    .confirmationDialog(
      model.confirmation?.question ?? "",
      isPresented: isConfirming,
      titleVisibility: .visible,
      presenting: model.confirmation,
    ) { confirmed in
      Button(role: .destructive) { model.confirm(confirmed) } label: { JournalCopy.delete.text }
        .tint(Palette.destructive)
      Button(role: .cancel, action: model.cancel) { JournalCopy.cancel.text }
    }
    // A note saved plays the system's success, as the editor closes on it
    // (UX-5).
    .sensoryFeedback(Haptics.saved, trigger: model.noteSaves)
    // A delete, or the count before Delete All, that failed plays the
    // system's failure, beside the line saying so (UX-5, FR-JRN-9).
    .sensoryFeedback(Haptics.failed, trigger: model.writeFailures)
    .tint(nil)
  }

  // MARK: Internal

  /// Whether the confirmation dialog shows: while the model waits for a
  /// confirmation. A dismissal cancels it, deleting nothing (ARCH-11).
  var isConfirming: Binding<Bool> {
    Binding { model.confirmation != nil } set: { isShown in
      if !isShown {
        model.cancel()
      }
    }
  }

  /// The list of draws, under a header for each day.
  var list: some View {
    List {
      if let place = model.failurePlaceAtTop, let failure = model.failureLine(at: place) {
        JournalFailureLine(failure, at: place)
      }
      statusLine
      ForEach(model.days) { section(for: $0) }
      if model.isSelecting {
        JournalDeleteAllFooter(model: model)
      }
      pageFailureLine
    }
    .reveals(model.failureToReveal, after: model.writeFailures, isRow: true)
    // One identifier for the page in every state, so a UI test can tell it
    // has reached the Journal whatever the journal holds.
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("journal.page")
    .toolbar {
      if model.canSelect {
        ToolbarItem(placement: Self.selectPlacement) { JournalSelectButton(model: model) }
      }
    }
    .bottomBar {
      if model.isSelecting {
        JournalSelectionBar(model: model)
      }
    }
  }

  /// Why the journal could not be read, or that it is empty; nothing while
  /// it lists entries.
  @ViewBuilder
  var statusLine: some View {
    if let failure = model.loadFailureCopy {
      failure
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
  }

  /// That a page of older entries could not be read, at the end of the
  /// list, where the wearer scrolled to, rather than at the top, out of
  /// sight; nothing otherwise.
  @ViewBuilder
  var pageFailureLine: some View {
    if model.pageFailed {
      JournalCopy.pageFailed
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.warning)
        .accessibilityIdentifier("journal.pageFailed")
    }
  }

  /// `day`'s section: its header, then its entries, newest first, with a line
  /// under each that could not be deleted. Each item makes one row, never one
  /// or none, so the list can count its rows without building them all.
  func section(for day: JournalDay) -> some View {
    Section {
      ForEach(JournalListItem.items(day.entries, failed: model.failedRows)) { item in
        switch item {
        case let .entry(entry): row(for: entry)
        case let .failure(id): JournalFailureLine(.deleteFailed, at: .row(id))
        }
      }
    } header: {
      JournalDayHeader(title: model.title(of: day, locale: locale))
    }
  }

  /// The row of `entry`, which opens its detail when tapped, or while
  /// choosing, chooses it, and reports its appearing to the model. A swipe,
  /// or VoiceOver's Delete action, deletes it with no confirmation, except
  /// while choosing.
  func row(for entry: JournalEntry) -> some View {
    Button {
      tap(entry)
    } label: {
      JournalRow(
        entry: entry,
        spokenTitle: model.spokenTitle(of: entry),
        thumbnail: model.thumbnail(for: entry),
        time: model.time(of: entry, locale: locale),
        stamp: model.stamp(of: entry),
        selection: JournalRow.Selection(isSelecting: model.isSelecting, isSelected: model.isSelected(entry.id)),
      )
    }
    .accessibilityAddTraits(model.isSelected(entry.id) ? .isSelected : [])
    .swipeActions {
      if !model.isSelecting {
        Button(role: .destructive) { model.delete(entry) } label: {
          Label { JournalCopy.delete.text } icon: { Image(systemName: "trash") }
        }
        .tint(Palette.destructive)
        .accessibilityIdentifier("journal.swipeDelete")
      }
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
        .reveals(model.deleteFailed(for: id) ? JournalCopy.deleteFailed : nil, after: model.writeFailures)
    }
  }

  /// What tapping `entry`'s row does: chooses it while choosing, else
  /// opens its detail.
  func tap(_ entry: JournalEntry) {
    if model.isSelecting {
      model.toggle(entry.id)
    } else {
      model.open(entry)
    }
  }

  /// The detail `route` shows, or `nil` for an entry neither loaded nor
  /// opened, which has no page.
  func detailView(for route: JournalRoute) -> JournalEntryDetailView? {
    switch route {
    case let .entry(id):
      model.detail(for: id, locale: locale).map { detail in
        JournalEntryDetailView(
          detail: detail,
          failure: model.deleteFailed(for: id) ? .deleteFailed : nil,
          isArtOpen: $model[isArtOpenOn: route],
          editNote: { model.editNote(id) },
          delete: { model.requestDelete(id) },
        )
      }
    }
  }

  // MARK: Private

  /// Where Select sits: the toolbar's top leading corner, across from the
  /// clock. The package's macOS test host has no such corner.
  private static var selectPlacement: ToolbarItemPlacement {
    #if os(watchOS)
    .topBarLeading
    #else
    .automatic
    #endif
  }

  @Environment(\.locale) private var locale
  @Environment(\.deckLook) private var look

  @Bindable private var model: JournalModel
}
