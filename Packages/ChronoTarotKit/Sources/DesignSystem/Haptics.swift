public import SwiftUI

/// Haptic tokens (DS-7, UX-5): what a draw feels like on the wrist.
///
/// Features play these through `sensoryFeedback(_:trigger:)` and never name a
/// `SensoryFeedback` of their own. A haptic never carries meaning alone: each
/// one plays as the screen changes too (A11Y-4). The one exception is a draw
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
}
