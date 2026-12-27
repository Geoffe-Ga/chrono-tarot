import SwiftUI
import Testing
@testable import DesignSystem

struct TokenTests {
  /// A rounded corner cuts in `radius * (1 - 1/√2)` at its diagonal. A
  /// notice's backing must cut in less than the notice's padding, or the
  /// corner of a wrapped line's words would spill onto the art (re: #146).
  @Test
  func `a notice's corners cut in less than its padding, so its words stay on the backing`() {
    let cutIn = Corner.notice * (1 - 1 / 2.squareRoot())
    #expect(cutIn < Spacing.small)
    #expect(Corner.notice > 0)
  }

  @Test
  func `spacing steps grow from small to large`() {
    #expect(Spacing.small < Spacing.medium)
    #expect(Spacing.medium < Spacing.large)
  }

  @Test
  func `a row's thumbnail is narrower than a tap target, so the row's name keeps the width`() {
    #expect(Spacing.rowThumbnail > Spacing.large)
    #expect(Spacing.rowThumbnail < Spacing.tapTarget)
  }

  @Test
  func `each type role has its own style`() {
    let styles = [
      Typography.cardTitle,
      Typography.heading,
      Typography.body,
      Typography.caption,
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

  @Test
  func `the Crown's step is a selection detent, unlike the draw and the reveal`() {
    #expect(Haptics.step == .selection)
    #expect(Haptics.step != Haptics.draw)
    #expect(Haptics.step != Haptics.reveal)
  }

  /// UX-5: saves play the system's success and failure patterns, which feel
  /// different from each other.
  @Test
  func `a save plays the system's success and a failed write its error`() {
    #expect(Haptics.saved == .success)
    #expect(Haptics.failed == .error)
    #expect(Haptics.saved != Haptics.failed)
  }
}
