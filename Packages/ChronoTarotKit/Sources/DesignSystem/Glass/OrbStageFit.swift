/// How the draw stage lays out the words and the orb under them
/// (docs/SPEC.md 6.3 and 15). The stage tries each layout in `allCases`
/// order and takes the first that fits the height it measures, so the orb
/// never lies over the words, and on every watch watchOS 26 runs on, at the
/// default text size, it lies whole on the page, clear of the page
/// indicator below it (#175).
public enum OrbStageFit: CaseIterable, Hashable, Sendable {
  /// The words at their usual spacing, and the orb in the height they leave,
  /// at its share of the width.
  case fitted

  /// On a shorter page the words and the orb draw closer together, so the
  /// orb keeps the height the wider gaps took.
  case tight

  /// On a page shorter still, as on the 40 mm watches, the prompt gives
  /// way: the deck's name, and the not-saved line when it shows, stay above
  /// the orb. The orb's label still says what it does.
  case compact

  /// Where even the deck's name leaves less than ``minimumOrbHeight``, at
  /// large Dynamic Type, the smallest orb and every word scroll instead, the
  /// orb first, so it is on the page and reachable from the start, and the
  /// words under it, so they are read from their beginning (re: #58).
  case scrolling

  // MARK: Public

  /// Whether the words and the orb sit in a scroll view.
  public var scrolls: Bool {
    self == .scrolling
  }

  /// Whether the prompt above the orb shows: everywhere but the compact
  /// layout, where it gives way to the orb.
  public var showsPrompt: Bool {
    self != .compact
  }

  /// The gap between the words, and between the words and the orb.
  public var spacing: Double {
    switch self {
    case .fitted,
         .scrolling: Spacing.medium
    case .compact,
         .tight: Spacing.small
    }
  }

  /// The least height the orb's area asks for: a tap target, so a layout
  /// that leaves the orb less does not fit, and the next one is tried.
  public var minimumOrbHeight: Double {
    OrbMetrics.minimumDiameter
  }

  /// The first layout that fits a stage `height` points high, where the
  /// words are `words(fit)` points high as `fit` lays them out: the rule
  /// the stage's `ViewThatFits` applies. Scrolling fits any height.
  public static func first(fitting height: Double, words: (Self) -> Double) -> Self {
    allCases.first { $0.scrolls || $0.requiredHeight(words: words($0)) <= height } ?? .scrolling
  }

  /// The least height this layout asks for under words `words` points high:
  /// the words, the gap, and the smallest orb. Scrolling asks for none.
  public func requiredHeight(words: Double) -> Double {
    scrolls ? .zero : words + spacing + minimumOrbHeight
  }

  /// The orb in a stage `width` by `height` with words `words` points high:
  /// its top, from the stage's top, and its diameter. A fitted orb is
  /// centred in the height the words above it and the gap leave; a scrolling
  /// one is at the top, above the words.
  public func orb(width: Double, height: Double, words: Double) -> (top: Double, diameter: Double) {
    let room = height - words - spacing
    let diameter = orbDiameter(width: width, height: room)
    return (scrolls ? .zero : words + spacing + (room - diameter) / 2, diameter)
  }

  // MARK: Internal

  /// The orb's diameter in an area `width` by `height`: its share of the
  /// area when fitted, and the smallest orb when scrolling, where the area
  /// has no height to share.
  func orbDiameter(width: Double, height: Double) -> Double {
    switch self {
    case .compact,
         .fitted,
         .tight: OrbMetrics.diameter(width: width, height: height)
    case .scrolling: OrbMetrics.minimumDiameter
    }
  }
}
