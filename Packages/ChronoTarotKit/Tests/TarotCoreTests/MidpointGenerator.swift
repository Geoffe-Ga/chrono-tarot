/// A generator that visits the midpoint of each of `slices` equal slices of
/// the `UInt64` range, in order, then starts again.
///
/// Value `k` is `floor((2k + 1) * 2^63 / slices)`. A uniform mapping of the
/// range onto `slices` cards therefore sends value `k` to card `k`, with no
/// value rejected, so a test can predict exactly which card each call gives.
struct MidpointGenerator: RandomNumberGenerator {
  // MARK: Lifecycle

  init(slices: UInt64) {
    self.slices = slices
  }

  // MARK: Internal

  /// How many values the generator has given.
  private(set) var calls: UInt64 = 0

  mutating func next() -> UInt64 {
    let twice = 2 * (calls % slices) + 1
    calls += 1
    return slices.dividingFullWidth((high: twice >> 1, low: (twice & 1) << 63)).quotient
  }

  // MARK: Private

  private let slices: UInt64
}
