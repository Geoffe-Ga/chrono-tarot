/// A button under the last day of the Journal's list (FR-JRN-6, FR-JRN-7).
enum JournalControl: Hashable {
  /// Select, which starts choosing.
  case select

  /// Delete N Entries.
  case deleteSelected

  /// Delete All.
  case deleteAll

  /// Done, which stops choosing.
  case selectDone
}
