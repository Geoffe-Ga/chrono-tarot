/// Where Liquid Glass can be drawn.
enum LiquidGlass {
  /// Whether this system draws Liquid Glass: always on the watch, whose
  /// minimum, watchOS 26.0, has every glass API (docs/SPEC.md Appendix B),
  /// and not on the package's macOS 15 test host.
  static var isAvailable: Bool {
    if #available(macOS 26.0, *) {
      true
    } else {
      false
    }
  }
}
