import SwiftUI
import Testing
@testable import DesignSystem

struct TokenTests {
  @Test
  func `spacing steps grow from small to large`() {
    #expect(Spacing.small < Spacing.medium)
    #expect(Spacing.medium < Spacing.large)
  }

  @Test
  func `each type role has its own style`() {
    let styles = [
      Typography.cardTitle,
      Typography.heading,
      Typography.body,
      Typography.caption,
      Typography.placeholder,
      Typography.orbGlyph,
    ]
    #expect(Set(styles).count == styles.count)
  }

  @Test
  func `secondary text is set apart from primary text`() {
    #expect(Palette.primaryText != Palette.secondaryText)
    #expect(Palette.warning != Palette.primaryText)
  }

  @Test
  func `the draw haptic marks a start and the reveal haptic a success, so the two feel different`() {
    #expect(Haptics.draw == .start)
    #expect(Haptics.reveal == .success)
    #expect(Haptics.draw != Haptics.reveal)
  }
}
