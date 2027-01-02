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
///
/// One write runs at a time. A delete asked for while another runs, which a
/// quick second swipe or a detail can do, waits its turn and is never dropped
/// (re: #199): a swipe's button shows only once the row is swiped, so
/// disabling it would tell the wearer nothing.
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

    forgetChoice()
    isSelecting = true
  }

  /// Stops choosing, forgetting what was chosen, and that Select All failed,
  /// whose button is gone.
  func endSelecting() {
    isSelecting = false
    forgetChoice()
    if case .chooseAll = failedWrite {
      forgetFailure()
    }
    if case .selected = confirmation {
      confirmation = nil
    }
  }

  /// Chooses the entry with `id`, or unchooses it if it is chosen, and leaves
  /// every other as it was, after Select All too. It does nothing unless the
  /// Journal is choosing.
  func toggle(_ id: UUID) {
    guard isSelecting else {
      return
    }

    choices += 1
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

  /// Runs the write asked for, if one was asked for and none is running,
  /// then each one asked for meanwhile, in turn. The Journal is read again
  /// once no write waits. A failure stays reported whatever the writes after
  /// it do, until the wearer asks for another once all have ended, or a load
  /// works.
  func completeWrite() async {
    guard !writing else {
      return
    }

    writing = true
    defer {
      writing = false
      keepsFailure = false
    }
    var isStale = false
    while let next = write {
      do {
        try await run(next)
        isStale = isStale || next.isDelete
        settle(next)
      } catch {
        report(error, of: next)
      }
      if isStale, waiting.isEmpty {
        isStale = false
        // The last write is over, so asking for it again is a retry.
        isReloading = true
        await load(findingArt: false)
        isReloading = false
      }
      write = waiting.isEmpty ? nil : waiting.removeFirst()
    }
  }

  /// Forgets the last failed write, unless it failed among the writes
  /// running now, whose failure the wearer has yet to see.
  internal func clearWriteFailure() {
    guard !keepsFailure else {
      return
    }

    forgetFailure()
  }

  /// Asks for `next`: now if no write runs, else after those that wait.
  /// Asked for now, it takes the line of an earlier failure away. The same
  /// write asked for again while it runs or waits runs once; one that has
  /// finished, such as a delete that failed, runs again, even while the
  /// reload after it still runs. A write that waits raises no
  /// write number, since the view's task keyed on it would be cancelled with
  /// the write it runs.
  internal func ask(_ next: JournalWrite) {
    guard write != nil else {
      clearWriteFailure()
      write = next
      writeNumber += 1
      return
    }

    if isReloading || write != next, !waiting.contains(next) {
      waiting.append(next)
    }
  }

  // MARK: Private

  /// Forgets the last failed write.
  private func forgetFailure() {
    deleteFailure = nil
    failedWrite = nil
    lastFailedWrite = nil
  }

  /// Leaves nothing chosen.
  private func forgetChoice() {
    choices += 1
    selection = []
    everyID = []
  }

  /// Notes that `done` worked: a delete among the writes running now that
  /// failed and has now worked on a retry is no longer reported.
  private func settle(_ done: JournalWrite) {
    if case let .delete(failed) = failedWrite, case let .delete(ids) = done {
      let left = failed.subtracting(ids)
      failedWrite = .delete(left)
      keepsFailure = keepsFailure && !left.isEmpty
    }
    clearWriteFailure()
  }

  /// Reports that `failed` failed with `error`, beside any other delete
  /// that failed among the writes running now, and tells VoiceOver.
  private func report(_ error: JournalError, of failed: JournalWrite) {
    let earlier = keepsFailure ? failedWrite : nil
    deleteFailure = error
    failedWrite = failed.joined(with: earlier)
    lastFailedWrite = failed
    writeFailures += 1
    keepsFailure = true
    announce(Self.announcement(of: failed))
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

    case let .chooseAll(choice):
      try await chooseAll(choice: choice)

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

  /// Takes the entries with `ids`, which the store has deleted, out of the
  /// list, pops their details, and says so.
  private func removeShown(_ ids: Set<UUID>) {
    list(entries.filter { !ids.contains($0.id) })
    unchoose(ids)
    path = JournalRoute.keeping(path) { !ids.contains($0) }
    onDeleted()
  }
}
