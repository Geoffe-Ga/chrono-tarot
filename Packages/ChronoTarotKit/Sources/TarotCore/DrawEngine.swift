/// Chooses the card a draw turns up (docs/SPEC.md 11).
///
/// The engine keeps no state, so every draw is independent of the ones before
/// it and the same card can come up twice running (RNG-4, ADR-0003). It reads
/// neither the time nor a seed (RNG-6): the only input is the generator the
/// caller passes (RNG-7), which is the operating system's secure generator in
/// the app (RNG-1) and a seeded one in tests.
public enum DrawEngine {
  /// One of the 78 positions, each equally likely.
  ///
  /// The choice is the standard library's uniform selection, which rejects
  /// the few generator values that would otherwise favour some positions, so
  /// it never reduces a random value with modulo arithmetic (RNG-2).
  public static func choose(using generator: inout some RandomNumberGenerator) -> CardPosition {
    CardPosition.allCases[Int.random(in: CardPosition.allCases.indices, using: &generator)]
  }
}
