public import SwiftUI

/// What the draw orb does and how VoiceOver and UI tests know it (A11Y-1).
/// The feature supplies all three, so its words stay in its own String
/// Catalog (docs/adr/0019).
public struct OrbAction {
  // MARK: Lifecycle

  /// An orb that VoiceOver reads as `label`, that UI tests find by
  /// `identifier`, and that runs `action` when pressed.
  public init(label: Text, identifier: String, action: @escaping @MainActor () -> Void) {
    self.label = label
    self.identifier = identifier
    self.action = action
  }

  // MARK: Internal

  let label: Text
  let identifier: String
  let action: @MainActor () -> Void
}
