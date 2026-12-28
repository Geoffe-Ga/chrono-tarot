public import SwiftUI

public extension View {
  /// Scrolls this list or page to `line` each time `endings` changes: the
  /// line that says how something the wearer asked for ended. It is read from
  /// its first word, at the top of the page. Its view carries `line` as its
  /// `id`. With `line` `nil`, which says the ending was told elsewhere,
  /// nothing moves.
  func reveals(_ line: (some Hashable)?, after endings: Int) -> some View {
    modifier(LineReveal(line: line, endings: endings))
  }
}

// MARK: - LineReveal

/// The scroll behind ``SwiftUICore/View/reveals(_:after:)``. A line that comes
/// in where a button near the screen's foot was would otherwise be cut off
/// there, and the haptic would be the only sign of how it ended (UX-5).
struct LineReveal<Line: Hashable>: ViewModifier {
  // MARK: Internal

  /// Where on the page the line's own top goes: the top, below the bar. Left
  /// to choose, SwiftUI scrolls as little as it can, so on a deck's page a
  /// line taller than the page came to rest on its end, with its first words
  /// behind the back button (re: #58).
  static var anchor: UnitPoint {
    .top
  }

  let line: Line?
  let endings: Int

  func body(content: Content) -> some View {
    ScrollViewReader { page in
      content.onChange(of: endings) {
        guard let target = Self.target(line, isVoiceOverOn: isVoiceOverOn) else {
          return
        }

        let style = RevealStyle(reduceMotion: reduceMotion)
        withAnimation(Motion.animation(forScroll: style, isLuminanceReduced: isLuminanceReduced)) {
          page.scrollTo(target, anchor: Self.anchor)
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
