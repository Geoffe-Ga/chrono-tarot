/// A generator that hands out the values it was given, in order and then
/// again, and counts them, so a test knows exactly what each draw reads.
///
/// It lives in TarotCore's tests, not TestSupport: they also run on Linux,
/// where TestSupport is not built (docs/adr/0012).
struct ScriptedGenerator: RandomNumberGenerator {
  // MARK: Lifecycle

  init(_ values: [UInt64]) {
    self.values = values
  }

  // MARK: Internal

  private(set) var calls = 0

  mutating func next() -> UInt64 {
    defer { calls += 1 }
    return values[calls % values.count]
  }

  // MARK: Private

  private let values: [UInt64]
}
