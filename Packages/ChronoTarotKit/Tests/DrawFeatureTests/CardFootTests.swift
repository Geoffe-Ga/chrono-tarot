import SwiftUI
import Testing
@testable import DrawFeature

/// The foot of the revealed card keeps the "Reversed" label clear of the
/// info button at every text size (#130, A11Y-2).
struct CardFootTests {
  // MARK: Internal

  @Test(arguments: DynamicTypeSize.allCases)
  func `the label stacks above the info button at the accessibility sizes, and sits beside it below them`(
    size: DynamicTypeSize,
  ) {
    let expected: CardFoot = Self.accessibilitySizes.contains(size) ? .stacked : .beside
    #expect(CardFoot.arrangement(for: size) == expected, "\(size)")
  }

  // MARK: Private

  /// The sizes Settings lists under Larger Accessibility Sizes, named here
  /// rather than read from `isAccessibilitySize`, so the test does not
  /// restate the rule it checks.
  private static let accessibilitySizes: Set<DynamicTypeSize> = [
    .accessibility1, .accessibility2, .accessibility3, .accessibility4, .accessibility5,
  ]
}
