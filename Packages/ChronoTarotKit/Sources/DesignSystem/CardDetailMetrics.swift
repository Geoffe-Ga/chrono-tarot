public import SwiftUI

/// How large a card's art is in card detail (docs/SPEC.md 6.3, S1).
///
/// The art sits beside the card's heading, at most ``artWidthFraction`` of
/// the screen's width. On a screen too short for that, the art shrinks until
/// the first meaning's heading and first line fit below it within the
/// page's safe area, so the meaning is on screen as detail opens on every
/// watch watchOS 26 runs on (owner ruling on #36, 2026-12-12). It never
/// shrinks below ``minimumArtWidth``.
public enum CardDetailMetrics {
  /// The art's width, as a fraction of the screen's, where the screen is
  /// tall enough (assumed default on #36).
  public static let artWidthFraction = 0.36

  /// The narrowest the art becomes on a short screen: still a card, not a
  /// swatch.
  public static let minimumArtWidth = 44.0

  /// The height the page keeps below the art and heading for the first
  /// meaning's heading and its first line, at the default text size. The
  /// page scales it with Dynamic Type.
  public static let firstMeaningLine = 40.0

  /// The height of a page `height` points high that shows within its safe
  /// area: below the bars over it, and above the screen's rounded foot.
  public static func visibleHeight(_ height: Double, insets: EdgeInsets) -> Double {
    height - insets.top - insets.bottom
  }

  /// The art's height on a screen `width` points wide, at the full fraction,
  /// for art `aspectRatio` wide over high.
  public static func artHeight(inWidth width: Double, aspectRatio: Double) -> Double {
    width * artWidthFraction / aspectRatio
  }

  /// The height the art and heading may take: the `visibleHeight` within the
  /// safe area, less the page's top padding, what sits above the art
  /// (`topHeight`, zero for nothing) with its gap, the gap below the art, and
  /// `firstLine` for the first meaning.
  public static func rowBudget(visibleHeight: Double, topHeight: Double, firstLine: Double) -> Double {
    let above = topHeight > 0 ? topHeight + Spacing.medium : 0
    return visibleHeight - Spacing.small - above - Spacing.medium - firstLine
  }

  /// The art's width on a screen `width` points wide whose page leaves
  /// `budget` points of height for the art, `nil` until the page has
  /// measured it: the full fraction where the art fits, narrower where it
  /// does not, and never below ``minimumArtWidth``.
  public static func artWidth(screenWidth width: Double, budget: Double?, aspectRatio: Double) -> Double {
    let full = width * artWidthFraction
    guard let budget else {
      return full
    }

    return max(minimumArtWidth, min(full, budget * aspectRatio))
  }
}
