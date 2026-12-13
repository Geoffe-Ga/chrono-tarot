import DesignSystem
import Testing

/// A watch screen watchOS 26 runs on, in points, with the navigation bar over
/// a pushed page as the S1 UI test measured it on that screen's simulator
/// (docs/SPEC.md 15, owner ruling on #36, 2026-12-12).
struct WatchScreen: CustomTestStringConvertible {
  /// Every screen size watchOS 26 runs on: Series 6 and later, SE (2nd
  /// generation) and later, and every Ultra. The sizes are the simulator
  /// device types' `profile.plist` screen at @2x.
  static let watchOS26: [Self] = [
    Self(name: "40 mm", width: 162, height: 197, bar: 47.5),
    Self(name: "41 mm", width: 176, height: 215, bar: 54),
    Self(name: "42 mm", width: 187, height: 223, bar: 56),
    Self(name: "44 mm", width: 184, height: 224, bar: 55),
    Self(name: "45 mm", width: 198, height: 242, bar: 60),
    Self(name: "46 mm", width: 208, height: 248, bar: 62),
    Self(name: "49 mm Ultra and Ultra 2", width: 205, height: 251, bar: 64),
    Self(name: "49 mm Ultra 3", width: 211, height: 257, bar: 66),
  ]

  let name: String
  let width: Double
  let height: Double
  let bar: Double

  /// The width of card detail's row of art and heading: the screen less
  /// the page's padding, `Spacing.small`, on each side.
  var rowWidth: Double {
    width - 2 * Spacing.small
  }

  var testDescription: String {
    name
  }
}
