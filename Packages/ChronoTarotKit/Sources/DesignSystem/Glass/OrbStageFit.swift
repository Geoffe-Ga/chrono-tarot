/// How the draw stage lays out the words and the orb under them
/// (docs/SPEC.md 6.3). The stage tries each layout in `allCases` order and
/// takes the first that fits the height it is given, so the orb never lies
/// over the words.
enum OrbStageFit: CaseIterable, Hashable {
  /// The orb takes the height the words leave, at its share of the width.
  case fitted

  /// Where the words leave less than ``minimumOrbHeight``, at large Dynamic
  /// Type, the words and the smallest orb scroll instead.
  case scrolling

  // MARK: Internal

  /// Whether the words and the orb sit in a scroll view.
  var scrolls: Bool {
    self == .scrolling
  }

  /// The least height the orb's area asks for: a tap target, so a layout
  /// that leaves the orb less does not fit, and the next one is tried.
  var minimumOrbHeight: Double {
    OrbMetrics.minimumDiameter
  }

  /// The orb's diameter in an area `width` by `height`: its share of the
  /// area when fitted, and the smallest orb when scrolling, where the area
  /// has no height to share.
  func orbDiameter(width: Double, height: Double) -> Double {
    switch self {
    case .fitted: OrbMetrics.diameter(width: width, height: height)
    case .scrolling: OrbMetrics.minimumDiameter
    }
  }
}
