import SwiftUI

/// What stands for a line when its page scrolls to it: as wide and as tall as
/// the line, but no taller than the page shows below the bar.
///
/// SwiftUI, asked only to show a view, scrolls as little as it can, which
/// leaves the controls around a line where they were. It lines up the end of
/// one taller than the page, so its first words went behind the back button.
/// Lining up its top instead took Buy under that button, though the line had
/// fitted (re: #58). A target that always fits needs neither.
///
/// A `List` knows only its rows, so it scrolls to the line itself. It shows a
/// row taller than the page from its first word without this.
struct RevealTarget<Line: Hashable>: View {
  /// The target's own identity on its page, apart from the line's.
  struct Identity: Hashable {
    let line: Line
  }

  let line: Line

  var body: some View {
    GeometryReader { proxy in
      Color.clear
        .containerRelativeFrame(.vertical) { room, _ in Self.height(line: proxy.size.height, room: room) }
        .id(Identity(line: line))
    }
  }

  /// How much of a line `line` points tall to show on a page with `room`
  /// points of height: all of it, or as much as there is room for.
  static func height(line: CGFloat, room: CGFloat) -> CGFloat {
    min(line, room)
  }
}
