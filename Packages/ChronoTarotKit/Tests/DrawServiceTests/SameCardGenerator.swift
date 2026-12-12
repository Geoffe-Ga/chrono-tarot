/// A generator whose every value is the largest, so every draw chooses the
/// same card: a uniform mapping of the range onto the deck sends it to the
/// last card, and rejects nothing. (Zero would not do: an unbiased mapping
/// rejects it for a deck of 78, and would ask again forever.)
struct SameCardGenerator: RandomNumberGenerator {
  mutating func next() -> UInt64 {
    .max
  }
}
