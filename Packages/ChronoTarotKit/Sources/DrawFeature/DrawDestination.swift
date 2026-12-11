/// What the Draw area presents over itself (ARCH-11). The sheet derives from
/// this value, so a dismissal always clears it.
public enum DrawDestination: Hashable, Identifiable, Sendable {
  /// The revealed card's detail (FR-DRAW-6).
  case cardDetail(CardDetail)

  /// Settings, opened from the gear on Draw (FR-SET-1). Its screen comes
  /// from DecksFeature, which AppShell hands to `DrawView` (ARCH-1).
  case settings

  // MARK: Public

  public var id: Self {
    self
  }
}
