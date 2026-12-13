import Foundation
import Journal

extension JournalStore {
  /// Which of `ids` the journal still holds, or why it could not be read,
  /// so the Journal pops an open detail only when its entry is gone from the
  /// store, never because a reload's window stopped short of it.
  func holding(_ ids: [UUID]) async -> Result<Set<UUID>, JournalError> {
    do {
      return try await .success(Set(entries().map(\.id)).intersection(ids))
    } catch {
      return .failure(error)
    }
  }
}
