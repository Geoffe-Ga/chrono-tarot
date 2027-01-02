/// A button of the Journal's whose failure the list tells (FR-JRN-6,
/// FR-JRN-7).
enum JournalControl: Hashable {
  /// Select, in the toolbar, which starts choosing.
  case select

  /// Select All, in the bar at the foot while choosing.
  case selectAll

  /// Delete N Entries, in the bar at the foot while choosing.
  case deleteSelected

  /// Delete All, under the last day while choosing.
  case deleteAll
}
