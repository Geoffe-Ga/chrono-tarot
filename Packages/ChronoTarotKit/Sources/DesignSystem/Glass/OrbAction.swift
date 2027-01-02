public import SwiftUI

/// What the draw orb does and how VoiceOver and UI tests know it (A11Y-1).
/// The feature supplies all three, so its words stay in its own String
/// Catalog (docs/adr/0019).
public struct OrbAction {
  // MARK: Lifecycle

  /// An orb that VoiceOver reads as `label`, that UI tests find by
  /// `identifier`, and that runs `action` when pressed, and also on Double
  /// Tap, the watch's primary-action gesture, while `answersDoubleTap`
  /// (UX-3). At rest it draws the eye while `attracts`, with a glimmer and a
  /// burst of sparks now and then (#281).
  public init(
    label: Text,
    identifier: String,
    answersDoubleTap: Bool = false,
    attracts: Bool = false,
    action: @escaping @MainActor () -> Void,
  ) {
    self.label = label
    self.identifier = identifier
    self.answersDoubleTap = answersDoubleTap
    self.attracts = attracts
    self.action = action
  }

  // MARK: Internal

  let label: Text
  let identifier: String
  let answersDoubleTap: Bool
  let attracts: Bool
  let action: @MainActor () -> Void
}
