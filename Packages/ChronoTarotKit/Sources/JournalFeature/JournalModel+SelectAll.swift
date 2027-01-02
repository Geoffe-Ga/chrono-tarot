import Foundation
import Journal

/// Select All in the Journal (FR-JRN-6, re: #279): it chooses every entry the
/// journal holds as the store answers, pages not loaded included, and no entry
/// saved afterwards.
///
/// It is read as a write is, in the view's task and one at a time
/// (``JournalWrite/chooseAll(choice:)``). Done, a row tapped, or leaving the
/// page while it is read calls it off, so a late answer never chooses what the
/// wearer did not.
public extension JournalModel {
  /// Whether every entry the journal is known to hold is chosen, so the button
  /// reads Deselect All. Unchoosing one, or a new draw listed at the top, makes
  /// it Select All again.
  var isAllChosen: Bool {
    guard !selection.isEmpty, entries.allSatisfy({ selection.contains($0.id) }) else {
      return false
    }

    return !hasMore || (!everyID.isEmpty && everyID.isSubset(of: selection))
  }

  /// Whether the button that chooses all, or unchooses all, can be used: to
  /// choose all, no write may run.
  var canChangeAll: Bool {
    isSelecting && (isAllChosen || write == nil)
  }

  /// Chooses every entry the journal holds, once the store has said which they
  /// are, or unchooses them if all are chosen. The Journal goes on choosing
  /// either way.
  func changeAll() {
    guard canChangeAll else {
      return
    }

    if isAllChosen {
      choices += 1
      selection = []
    } else {
      ask(.chooseAll(choice: choices))
    }
  }

  // MARK: Internal

  /// Chooses every entry the store holds, unless the wearer has changed the
  /// choice since `choice`, or left. Then a failure is not reported either,
  /// since nothing waits for the answer.
  internal func chooseAll(choice: Int) async throws(JournalError) {
    let answer = await everyEntry()
    guard !Task.isCancelled, choice == choices else {
      return
    }

    let ids = try answer.get()
    everyID = ids
    selection = ids
  }

  /// Takes out of the selection, after the reload numbered `load` read `page`,
  /// each entry the journal no longer holds, so its count stays true, and the
  /// count in a question already asked. Entries of `page` are held. The store
  /// is asked only if others are chosen, such as those of pages not loaded; if
  /// it cannot answer, they stay chosen, and deleting one that is gone does
  /// nothing. A Journal with nothing left to choose stops choosing.
  internal func checkSelection(after load: Int, in page: [JournalEntry]) async {
    guard isSelecting else {
      return
    }
    guard canSelect else {
      endSelecting()
      return
    }

    let unseen = selection.subtracting(page.map(\.id))
    guard !unseen.isEmpty, case let .success(held) = await everyEntry(), isCurrent(load) else {
      return
    }

    unchoose(unseen.subtracting(held))
  }

  /// Takes the entries with `gone`, which the journal no longer holds, out of
  /// the selection and out of a question about it.
  internal func unchoose(_ gone: Set<UUID>) {
    guard !gone.isEmpty else {
      return
    }

    selection.subtract(gone)
    everyID.subtract(gone)
    if case let .selected(asked) = confirmation {
      let left = asked.subtracting(gone)
      confirmation = left.isEmpty ? nil : .selected(left)
    }
  }

  // MARK: Private

  /// The id of every entry the journal holds, or why it could not be read.
  private func everyEntry() async -> Result<Set<UUID>, JournalError> {
    do {
      return try await .success(store.ids())
    } catch {
      return .failure(error)
    }
  }
}
