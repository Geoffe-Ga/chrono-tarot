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
}
