import Testing

/// Draw's first page on a watch screen watchOS 26 runs on, in points, as the
/// accessibility hierarchy showed it on that screen's watchOS 26.2 simulator
/// at the default text size (#175). The stage is the area under the gear's
/// row that holds the words and the orb: it starts at the foot of the gear,
/// and ends at the page's safe area less its padding. The page indicator
/// lies over the foot of the screen, below the stage.
struct DrawPage: CustomTestStringConvertible {
  /// Every screen size watchOS 26 runs on (docs/SPEC.md 15), measured from
  /// the gear's frame, the stage's foot and the page indicator's frame.
  static let watchOS26: [Self] = [
    Self(name: "40 mm", width: 162, stageTop: 88, stageBottom: 167, indicatorTop: 183),
    Self(name: "41 mm", width: 176, stageTop: 94, stageBottom: 185, indicatorTop: 198),
    Self(name: "42 mm", width: 187, stageTop: 96, stageBottom: 188, indicatorTop: 206),
    Self(name: "44 mm", width: 184, stageTop: 94.5, stageBottom: 198, indicatorTop: 209),
    Self(name: "45 mm", width: 198, stageTop: 99, stageBottom: 211, indicatorTop: 224),
    Self(name: "46 mm", width: 208, stageTop: 101, stageBottom: 208, indicatorTop: 230),
    Self(name: "49 mm Ultra and Ultra 2", width: 205, stageTop: 103, stageBottom: 208, indicatorTop: 233),
    Self(name: "49 mm Ultra 3", width: 211, stageTop: 104.5, stageBottom: 213, indicatorTop: 239),
  ]

  let name: String
  let width: Double
  let stageTop: Double
  let stageBottom: Double
  let indicatorTop: Double

  /// The stage's width: the screen less the page's padding and the safe
  /// area's 2 points a side, which put the gear's trailing edge 6 points in
  /// from the screen's edge on every simulator.
  var stageWidth: Double {
    width - 12
  }

  var stageHeight: Double {
    stageBottom - stageTop
  }

  var testDescription: String {
    name
  }
}
