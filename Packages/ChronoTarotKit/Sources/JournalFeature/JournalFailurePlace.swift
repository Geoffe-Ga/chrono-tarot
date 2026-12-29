import Foundation

/// Where the Journal's list says that a delete, or the count before one,
/// failed: beside what the wearer used, so the line is where they are looking
/// (UX-5). An entry's own page says it too, under Delete Entry.
enum JournalFailurePlace: Hashable {
  /// At the top of the list: a delete of an entry the list does not hold,
  /// which has no row to say it under.
  case top

  /// Under the row of the entry with this id.
  case row(UUID)

  /// Under the button that asked for it, or under Select, once the wearer has
  /// stopped choosing and that button is gone.
  case control(JournalControl)
}
