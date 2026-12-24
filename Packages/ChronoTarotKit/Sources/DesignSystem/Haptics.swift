public import SwiftUI

/// Haptic tokens (DS-7, UX-5): what a draw feels like on the wrist.
///
/// Features play these through `sensoryFeedback(_:trigger:)` and never name a
/// `SensoryFeedback` of their own. A haptic never carries meaning alone: each
/// one plays as the screen changes too (UX-5). The one exception is a draw
/// again under quick reveal or on a dim screen that turns up the card already
/// on show, the same way up: the screen cannot change, and the reveal haptic
/// is the only sign the draw happened (assumed default on #137).
public enum Haptics {
  /// The draw beginning: the orb starting to become the drawn card, or the
  /// new card starting to turn over in the last one's place (assumed default
  /// on #30: `.start`).
  public static let draw = SensoryFeedback.start

  /// The card landing face up, at the end of its reveal or at once with
  /// quick reveal (assumed default on #30: `.success`, so it feels unlike
  /// the draw).
  public static let reveal = SensoryFeedback.success

  /// The Digital Crown's detent as it steps from one card to the next in a
  /// group's list (UX-4, UX-5; assumed default on #36: `.selection`, the
  /// system's tick for a value that moves one step). It plays as the
  /// focused card changes, so the list moving is the change on screen.
  public static let step = SensoryFeedback.selection

  /// A write the wearer asked for, such as a note, was saved: the system's
  /// success pattern (UX-5). It plays as the editor closes on the saved
  /// note.
  public static let saved = SensoryFeedback.success

  /// A write the wearer asked for failed: the system's error pattern
  /// (UX-5, FR-JRN-9). It plays as the editor shows why.
  public static let failed = SensoryFeedback.error
}
