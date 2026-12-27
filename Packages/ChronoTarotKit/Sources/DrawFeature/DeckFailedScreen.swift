/// The deck-failure screen, as the Draw area shows it (FR-DRAW-8).
///
/// `DrawScreen` makes one when the deck has failed to load, so
/// `DeckFailedView` takes Retry's title from here rather than choosing it
/// itself, and Double Tap reads the same state (ARCH-12).
struct DeckFailedScreen: Equatable {
  // MARK: Lifecycle

  /// The failure screen while a Retry is loading the deck, or while none is.
  init(isRetrying: Bool) {
    self.isRetrying = isRetrying
    self.retryTitle = isRetrying ? .retryingButton : .retryButton
  }

  // MARK: Internal

  /// Whether a Retry is loading the deck now, which disables Retry and
  /// Double Tap.
  let isRetrying: Bool

  /// Retry's title: Retry while none is running, and that it is retrying
  /// while one is.
  let retryTitle: DrawCopy
}
