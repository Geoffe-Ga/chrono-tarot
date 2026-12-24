public import Foundation
public import Journal

/// Deleting in the Journal: one entry by swipe with no confirmation
/// (FR-JRN-5), several by selection after a confirmation stating the count
/// (FR-JRN-6), all after one stating the count and that it cannot be undone
/// (FR-JRN-7), and one from its own detail after a confirmation.
///
/// Rows leave only once the store has deleted them: a delete that fails
/// leaves every row in place and says so (ARCH-9). A detail whose entry is
/// deleted is popped at once, not left to the next reload (re: #41, PR #189
/// review). Each delete is followed by a reload, which every read already
/// started cannot overtake, so the pages behind it close up with no entry
/// skipped (re: #182).
public extension JournalModel {
  /// Whether "Delete N Entries" is offered: some entries are chosen and no
  /// delete runs.
  var canDeleteSelected: Bool {
    isSelecting && !selection.isEmpty && write == nil
  }

  /// Whether the selection controls are offered: the Journal lists an
  /// entry, so there is something to choose.
  var canSelect: Bool {
    !entries.isEmpty
  }

  /// Whether "Delete All" is offered: the Journal lists an entry and no
  /// delete runs.
  var canDeleteAll: Bool {
    !entries.isEmpty && write == nil
  }

  /// Whether the entry with `id` is chosen.
  func isSelected(_ id: UUID) -> Bool {
    isSelecting && selection.contains(id)
  }

  /// Starts choosing entries to delete, with none chosen. It does nothing
  /// while the Journal lists no entry.
  func beginSelecting() {
    guard canSelect else {
      return
    }

    selection = []
    isSelecting = true
  }

  /// Stops choosing, forgetting what was chosen.
  func endSelecting() {
    isSelecting = false
    selection = []
    if case .selected = confirmation {
      confirmation = nil
    }
  }

  /// Chooses the entry with `id`, or unchooses it if it is chosen. It does
  /// nothing unless the Journal is choosing.
  func toggle(_ id: UUID) {
    guard isSelecting else {
      return
    }

    if selection.remove(id) == nil {
      selection.insert(id)
    }
  }

  /// Deletes `entry` with no confirmation, as a swipe does (FR-JRN-5).
  func delete(_ entry: JournalEntry) {
    ask(.delete([entry.id]))
  }

  /// Asks the wearer to confirm deleting the chosen entries, if any are
  /// chosen. Nothing is deleted until they confirm.
  func requestDeleteSelected() {
    guard canDeleteSelected else {
      return
    }

    confirmation = .selected(selection)
  }

  /// Counts every entry the journal holds, then asks the wearer to confirm
  /// deleting them all (FR-JRN-7). The count is the store's, not the
  /// entries loaded.
  func requestDeleteAll() {
    guard canDeleteAll else {
      return
    }

    ask(.countAll)
  }

  /// The line saying what failed: the count before Delete All, or a
  /// delete. A failed count deleted nothing, so it never reads as a
  /// failed delete.
  internal var writeFailureCopy: JournalCopy? {
    failedWrite.map { $0 == .countAll ? .countFailed : .deleteFailed }
  }

  /// Whether the last write was a delete of the entry with `id` that
  /// failed, so its detail, which stays shown, says so.
  internal func deleteFailed(for id: UUID) -> Bool {
    switch failedWrite {
    case let .delete(ids),
         let .deleteSelected(ids):
      ids.contains(id)
    case .deleteAll:
      true
    case .countAll,
         nil:
      false
    }
  }

  /// Asks the wearer to confirm deleting the entry with `id`, from its
  /// detail.
  func requestDelete(_ id: UUID) {
    confirmation = .entry(id)
  }

  /// Deletes what `confirmed` names: the wearer said yes.
  func confirm(_ confirmed: JournalConfirmation) {
    confirmation = nil
    switch confirmed {
    case let .selected(ids): ask(.deleteSelected(ids))
    case .all: ask(.deleteAll)
    case let .entry(id): ask(.delete([id]))
    }
  }

  /// Drops the confirmation and deletes nothing: the wearer said no, or
  /// dismissed it. Choosing goes on as it was.
  func cancel() {
    confirmation = nil
  }

  /// Runs the write asked for, if one was asked for and none is running.
  func completeWrite() async {
    guard let write, !writing else {
      return
    }

    writing = true
    defer {
      writing = false
      self.write = nil
    }
    do {
      try await run(write)
    } catch {
      deleteFailure = error
      failedWrite = write
      writeFailures += 1
      return
    }
    deleteFailure = nil
    failedWrite = nil
    guard write != .countAll else {
      return
    }

    await load(findingArt: false)
  }

  // MARK: Private

  private func ask(_ next: JournalWrite) {
    guard write == nil else {
      return
    }

    write = next
    writeNumber += 1
  }

  /// Runs `write` against the store and, once the store has done it,
  /// shows the result.
  private func run(_ write: JournalWrite) async throws(JournalError) {
    switch write {
    case .countAll:
      let count = try await store.count()
      if count > 0 {
        confirmation = .all(count: count)
      }

    case let .delete(ids):
      overtakeReads()
      try await store.delete(ids)
      removeShown(ids)

    case let .deleteSelected(ids):
      overtakeReads()
      try await store.delete(ids)
      removeShown(ids)
      endSelecting()

    case .deleteAll:
      overtakeReads()
      try await store.deleteAll()
      removeShown(Set(entries.map(\.id)).union(opened.keys))
      endSelecting()
    }
  }

  /// Takes the entries with `ids` out of the list, and pops their details.
  private func removeShown(_ ids: Set<UUID>) {
    entries.removeAll { ids.contains($0.id) }
    days = JournalDay.group(entries, calendar: calendar)
    selection.subtract(ids)
    path = JournalRoute.keeping(path) { !ids.contains($0) }
  }
}
