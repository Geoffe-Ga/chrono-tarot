public import SwiftUI

public extension View {
  /// Marks what the wearer wrote as private, and hides it whenever the app
  /// is not the active one (NFR-8, UX-6, re: #199).
  ///
  /// The system redacts what is marked private in Always On. For the app
  /// switcher Apple documents only that it shows a snapshot, taken as the app
  /// goes to the background, so the app does not rely on the system there: it
  /// redacts the note itself as soon as its scene stops being active.
  ///
  /// Every view that shows a note carries this, and none marks a note with
  /// `privacySensitive()` alone.
  func privateNote() -> some View {
    modifier(PrivateNote())
  }
}

// MARK: - PrivateNote

/// Redacts its content for privacy while the scene is not active.
private struct PrivateNote: ViewModifier {
  // MARK: Internal

  func body(content: Content) -> some View {
    content
      .privacySensitive()
      .redacted(reason: scenePhase == .active ? [] : .privacy)
  }

  // MARK: Private

  @Environment(\.scenePhase) private var scenePhase
}
