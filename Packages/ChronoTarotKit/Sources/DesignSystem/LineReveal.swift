public import SwiftUI

public extension View {
  /// Scrolls this list or page to `line` each time `endings` changes: the
  /// line that says how something the wearer asked for ended. The page moves
  /// no further than shows the whole line, or its first words where the line is
  /// taller than the page. Its view is marked ``revealed(as:)``. With `line`
  /// `nil`, which says the ending was told elsewhere, nothing moves.
  ///
  /// `isRow` is for a `List`, where the line is a row.
  func reveals(_ line: (some Hashable)?, after endings: Int, isRow: Bool = false) -> some View {
    modifier(LineReveal(line: line, endings: endings, isRow: isRow))
  }

  /// Makes this view the line that ``reveals(_:after:)`` scrolls to as `line`.
  func revealed(as line: some Hashable) -> some View {
    background { RevealTarget(line: line) }.id(line)
  }
}

// MARK: - LineReveal

/// The scroll behind ``SwiftUICore/View/reveals(_:after:)``. A line that comes
/// in where a button near the screen's foot was would otherwise be cut off
/// there, and the haptic would be the only sign of how it ended (UX-5).
struct LineReveal<Line: Hashable>: ViewModifier {
  // MARK: Internal

  let line: Line?
  let endings: Int
  let isRow: Bool

  func body(content: Content) -> some View {
    ScrollViewReader { page in
      content.onChange(of: endings) {
        guard let target = Self.target(line, isVoiceOverOn: isVoiceOverOn) else {
          return
        }

        let style = RevealStyle(reduceMotion: reduceMotion)
        withAnimation(Motion.animation(forScroll: style, isLuminanceReduced: isLuminanceReduced)) {
          if isRow {
            page.scrollTo(target)
          } else {
            page.scrollTo(RevealTarget.Identity(line: target))
          }
        }
      }
    }
  }

  /// The line to scroll to, or `nil` for none. VoiceOver scrolls to what it
  /// reads, so under it the page is left where its cursor is.
  static func target(_ line: Line?, isVoiceOverOn: Bool) -> Line? {
    isVoiceOverOn ? nil : line
  }

  // MARK: Private

  @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
}
