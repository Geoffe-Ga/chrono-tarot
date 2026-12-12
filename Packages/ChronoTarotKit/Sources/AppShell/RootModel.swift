public import Observation

/// The app's root navigation state: which of the three areas is showing.
///
/// The app opens on Draw (docs/SPEC.md 6.1). The selection is a plain value the
/// paged `TabView` writes. The Journal reloads when it changes, and also when a
/// draw is saved (`CompositionRoot.journalReloadKey`), so nothing depends on
/// when it changes: watchOS 26 reports a swipe as it starts and watchOS 27 at
/// its halfway point, and the same code has to be correct on both.
@MainActor
@Observable
public final class RootModel {
  // MARK: Lifecycle

  /// Creates the model with Draw selected.
  public init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Public

  /// The area on screen.
  public var selectedArea: Area = .draw
}
