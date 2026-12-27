/// A point in time for the test clocks: an offset from their fixed origin.
///
/// The test clocks never read the real time (ARCH-6), so their instants are
/// plain values that only move when a test moves them.
public struct TestInstant: InstantProtocol {
  // MARK: Lifecycle

  /// The instant `offset` after the origin.
  public init(offset: Duration) {
    self.offset = offset
  }

  // MARK: Public

  /// The origin, where every test clock stands.
  public static let zero = Self(offset: .zero)

  /// How far the instant is from the origin.
  public let offset: Duration

  public static func < (lhs: Self, rhs: Self) -> Bool {
    lhs.offset < rhs.offset
  }

  public func advanced(by duration: Duration) -> Self {
    Self(offset: offset + duration)
  }

  public func duration(to other: Self) -> Duration {
    other.offset - offset
  }
}
