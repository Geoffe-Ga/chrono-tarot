import SwiftUI

/// How the foot of the revealed card lays out its "Reversed" label and its
/// info button (#130).
///
/// Side by side, the label at the leading corner and the button at the
/// trailing one, until the text reaches the accessibility sizes, where the
/// label could run into the button's 44 pt target; there the label stacks
/// above the button (A11Y-2). A card too narrow for the two side by side
/// stacks them at any size (`CardOverlay`, re: #58).
enum CardFoot: Equatable {
  /// The label at the leading corner and the info button at the trailing
  /// one, on one line, where the card is wide enough.
  case beside

  /// The label above the info button.
  case stacked

  // MARK: Internal

  /// The arrangement for text at `size`.
  nonisolated static func arrangement(for size: DynamicTypeSize) -> Self {
    size.isAccessibilitySize ? .stacked : .beside
  }
}
