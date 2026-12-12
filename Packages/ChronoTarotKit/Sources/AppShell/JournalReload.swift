/// What the Journal's list is reloaded on: a change of either part reloads
/// it (docs/SPEC.md 6.1).
///
/// The page part reloads it on every change of page, and the saves part on
/// every draw saved, whatever page is showing. So a draw whose save finishes
/// after the wearer has swiped to the Journal still shows up there, and
/// nothing depends on when the platform reports the swipe: watchOS 26
/// reports it as it starts and watchOS 27 at its halfway point.
public struct JournalReload: Hashable, Sendable {
  /// The area on screen.
  public let area: Area

  /// How many draws have been saved since launch.
  public let saves: Int
}
