import Foundation
import Journal

extension JournalStore {
  /// The entries among `ids` the journal still holds, as saved now, or why
  /// it could not be read, so the Journal pops an open detail only when its
  /// entry is gone from the store, never because a reload's window stopped
  /// short of it, and an open detail shows its note as now saved. Only
  /// those entries are read (re: #182).
  func held(_ ids: [UUID]) async -> Result<[JournalEntry], JournalError> {
    do {
      return try await .success(holding(Set(ids)))
    } catch {
      return .failure(error)
    }
  }
}
