import Foundation

/// The real world, read here and nowhere else (ARCH-6).
public extension CompositionRoot {
  /// The composition root the app runs on: the operating system's secure
  /// generator (RNG-1) and the real clock.
  static func live() -> CompositionRoot {
    CompositionRoot(generator: SystemRandomNumberGenerator()) { Date.now }
  }
}
