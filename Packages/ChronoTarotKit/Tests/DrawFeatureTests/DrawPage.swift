import DesignSystem
import Testing

/// Draw's first page on a watch screen watchOS 26 runs on, in points, as the
/// accessibility hierarchy showed it on that screen's watchOS 26.2 simulator
/// at the default text size (#175, #281). The stage is the area that holds the
/// words and the orb: the page's safe area less its padding. The gear and the
/// card of the day's control lie above it, level with the clock. The page indicator
/// lies over the foot of the screen, below the stage.
struct DrawPage: CustomTestStringConvertible {
  /// Every screen size watchOS 26 runs on (docs/SPEC.md 15), measured from
  /// the page's safe area, the stage's foot and the page indicator's frame.
  static let watchOS26: [Self] = [
    Self(name: "40 mm", width: 162, barHeight: 40, stageBottom: 167, indicatorTop: 183),
    Self(name: "41 mm", width: 176, barHeight: 46, stageBottom: 185, indicatorTop: 198),
    Self(name: "42 mm", width: 187, barHeight: 48, stageBottom: 188, indicatorTop: 206),
    Self(name: "44 mm", width: 184, barHeight: 46.5, stageBottom: 198, indicatorTop: 209),
    Self(name: "45 mm", width: 198, barHeight: 51, stageBottom: 211, indicatorTop: 224),
    Self(name: "46 mm", width: 208, barHeight: 53, stageBottom: 208, indicatorTop: 230),
    Self(name: "49 mm Ultra and Ultra 2", width: 205, barHeight: 55, stageBottom: 208, indicatorTop: 233),
    Self(name: "49 mm Ultra 3", width: 211, barHeight: 56.5, stageBottom: 213, indicatorTop: 239),
  ]

  let name: String
  let width: Double

  /// The height of the strip at the top of the screen that the clock is in:
  /// the page's safe area starts at its foot.
  let barHeight: Double

  let stageBottom: Double
  let indicatorTop: Double

  /// The stage's width: the screen less the page's padding and the safe
  /// area's 2 points a side, on every simulator.
  var stageWidth: Double {
    width - 12
  }

  /// The page's padding under the clock's strip.
  var stageTop: Double {
    barHeight + Spacing.small
  }

  var stageHeight: Double {
    stageBottom - stageTop
  }

  var testDescription: String {
    name
  }
}
