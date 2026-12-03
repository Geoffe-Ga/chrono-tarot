/// A deterministic random number generator for tests (docs/SPEC.md 9.3, QE-7).
///
/// SplitMix64: the same seed always gives the same sequence, so a test can
/// assert the exact card a draw chooses. It lives in TestSupport, which only
/// test targets link, because nothing in the app may seed a generator (RNG-6).
public struct SeededGenerator: RandomNumberGenerator, Sendable {
  // MARK: Lifecycle

  /// Creates a generator whose sequence is fixed by `seed`.
  public init(seed: UInt64) {
    self.state = seed
  }

  // MARK: Public

  /// The next value of the sequence.
  public mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }

  // MARK: Private

  private var state: UInt64
}
