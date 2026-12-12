/// What Reference's deck is loaded on: a change of either part runs the load
/// task again (ARCH-8).
///
/// The load only reads the deck while the page is shown
/// (`CompositionRoot.loadReferenceIfShown()`), so swiping to Reference loads
/// it, swiping away cancels a load still running, and each Retry loads once
/// more. Once the deck is read, a load reads nothing.
public struct ReferenceLoad: Hashable, Sendable {
  /// Whether Reference is the page on screen.
  public let isShown: Bool

  /// How many Retries have been asked for.
  public let attempt: Int
}
