/// What one draw turned up: a position, and which way up it lies.
public struct DrawnCard: Hashable, Sendable {
  // MARK: Lifecycle

  /// The card at `position`, lying `orientation`.
  public init(position: CardPosition, orientation: Orientation) {
    self.position = position
    self.orientation = orientation
  }

  // MARK: Public

  /// The position drawn.
  public let position: CardPosition

  /// Which way up it lies.
  public let orientation: Orientation
}
