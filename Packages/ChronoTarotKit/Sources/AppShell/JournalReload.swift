/// What the Journal's list is reloaded on: a change of either part reloads
/// it (docs/SPEC.md 6.1).
///
/// The page part reloads it on every change of page, the saves part on
/// every draw saved, and the notes part on every note saved from Draw's card
/// detail, whatever page is showing. So a draw whose save finishes
/// after the wearer has swiped to the Journal still shows up there, and
/// nothing depends on when the platform reports the swipe: watchOS 26
/// reports it as it starts and watchOS 27 at its halfway point.
public struct JournalReload: Hashable, Sendable {
  /// The area on screen.
  public let area: Area

  /// How many draws have been saved since launch.
  public let saves: Int

  /// How many notes have been saved from Draw since launch (FR-DRAW-6).
  public let notes: Int
}
