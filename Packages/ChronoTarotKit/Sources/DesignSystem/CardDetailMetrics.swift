public import SwiftUI

/// How large a card's art is in card detail (docs/SPEC.md 6.3, S1).
///
/// The art sits beside the card's heading, in a row the page gives a
/// height budget: what the page's safe area leaves above the first
/// meaning's heading and first line. The row is as tall as the taller of the
/// art and the heading, so both must fit the budget for the meaning to be on
/// screen as detail opens, on every watch watchOS 26 runs on (owner ruling on
/// #36, 2026-12-12).
///
/// The art takes ``artWidthFraction`` of the row's width where that fits.
/// Otherwise it narrows: first until its own height fits the budget, then
/// further while the heading, which gains the width the art gives up, is
/// still too tall. It never narrows below ``minimumArtWidth``; a heading too
/// tall even then, as at the largest accessibility text sizes, pushes the
/// meaning down and the page scrolls to it.
public enum CardDetailMetrics {
  // MARK: Public

  /// The art's width, as a fraction of the row's, where the screen is tall
  /// enough (assumed default on #36).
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

  /// The height the art and heading may take: the `visibleHeight` within the
  /// safe area, less the page's top padding, the gap below the row, and
  /// `firstLine` for the first meaning.
  public static func rowBudget(visibleHeight: Double, firstLine: Double) -> Double {
    visibleHeight - Spacing.small - Spacing.medium - firstLine
  }

  /// The art's width in a row `rowWidth` points wide whose page leaves
  /// `budget` points of height for the row, `nil` until the page has
  /// measured it, beside a heading `headingHeight(width)` points tall when
  /// `width` points wide.
  public static func artWidth(
    rowWidth: Double,
    budget: Double?,
    aspectRatio: Double,
    headingHeight: (Double) -> Double,
  ) -> Double {
    let full = rowWidth * artWidthFraction
    guard let budget else {
      return full
    }

    var width = max(minimumArtWidth, min(full, budget * aspectRatio))
    while width > minimumArtWidth, headingHeight(rowWidth - width - Spacing.medium) > budget {
      width = max(minimumArtWidth, width - narrowingStep)
    }
    return width
  }

  // MARK: Internal

  /// How far the art narrows at a time while the heading beside it is too
  /// tall.
  static let narrowingStep = 1.0
}
