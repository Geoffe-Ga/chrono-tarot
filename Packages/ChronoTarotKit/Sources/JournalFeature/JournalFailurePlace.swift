import Foundation

/// Where the Journal's list says that a delete, the count before one, or Select
/// All failed: beside what the wearer used, where that is in the list, and
/// otherwise at its top (UX-5). An entry's own page says it too, under Delete
/// Entry.
enum JournalFailurePlace: Hashable {
  /// At the top of the list: a delete of an entry the list does not hold,
  /// which has no row to say it under.
  case top

  /// Under the row of the entry with this id.
  case row(UUID)

  /// For this button: under Delete All, and at the top of the list for the
  /// others, which are not in it. There the line scrolls, so it can be read
  /// whole at every text size, as one in the bar at the foot could not. A delete
  /// whose button went as the wearer stopped choosing is told for Select.
  case control(JournalControl)
}
