import SwiftUI

/// How the foot of the revealed card lays out its "Reversed" label and its
/// info button (#130).
///
/// Side by side, the label at the leading corner and the button at the
/// trailing one, until the text reaches the accessibility sizes, where the
/// label could run into the button's 44 pt target; there the label stacks
/// above the button and wraps (A11Y-2).
enum CardFoot: Equatable {
  /// The label at the leading corner and the info button at the trailing
  /// one, on one line.
  case beside

  /// The label above the info button, wrapping across the card's width.
  case stacked

  // MARK: Internal

  /// The arrangement for text at `size`.
  nonisolated static func arrangement(for size: DynamicTypeSize) -> Self {
    size.isAccessibilitySize ? .stacked : .beside
  }
}
