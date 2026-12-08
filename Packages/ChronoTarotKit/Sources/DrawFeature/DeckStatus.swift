/// Whether the Draw area has its deck (FR-DRAW-1, FR-DRAW-8).
public enum DeckStatus: Hashable, Sendable {
  /// The deck has not loaded yet.
  case loading

  /// The deck loaded; it has this name.
  case ready(name: String)

  /// The deck could not be loaded, so nothing can be drawn. Draw shows a
  /// screen that says so, with a Retry (`DrawModel.requestRetry()`).
  case failed
}
