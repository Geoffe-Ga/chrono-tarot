public import SwiftUI

public extension View {
  /// Lays this sheet's content on a ground of its own: the deck's gradient,
  /// dimmed, in `look`, or black before a deck is read.
  ///
  /// The system's ground lets what is behind a sheet glow through it. Over a
  /// pale card or a bright orb, grey words and button labels then fall below
  /// 4.5:1 (A11Y-3, re: #58), and no API says how much shows through. This
  /// one is opaque, so what words lie on is known whatever the art or the
  /// deck. Every sheet's content carries it, inside its `sheet`.
  ///
  /// It is a background, not a `presentationBackground` of a view: with one,
  /// a page pushed in the sheet ignores `scrollTo`, so ``reveals(_:after:)``
  /// left a deck's page at its top (watchOS 26.2, re: #58).
  func sheetGround(_ look: DeckLook?) -> some View {
    background { SheetGround(stops: look?.backdrop ?? []) }
  }
}

// MARK: - SheetGround

/// What a sheet lies on: opaque, still and never hit.
struct SheetGround: View {
  /// The deck's gradient, or nothing before a deck is read.
  let stops: [DeckTint]

  var body: some View {
    ZStack {
      Palette.sheetBase
      DeckGradient(stops: stops, isAnimating: false)
      Palette.sheetDim
    }
    .ignoresSafeArea()
  }
}

#Preview("Words in a sheet, at the largest text size") {
  VStack(alignment: .leading, spacing: Spacing.small) {
    Text(verbatim: "Upright").foregroundStyle(Palette.primaryText)
    Text(verbatim: "500 characters left").foregroundStyle(Palette.secondaryText)
    Text(verbatim: "The note was not saved").foregroundStyle(Palette.warning)
  }
  .font(Typography.body)
  .dynamicTypeSize(.accessibility5)
  .background {
    SheetGround(stops: [
      DeckTint(red: 0x1B, green: 0x10, blue: 0x30),
      DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A),
    ])
  }
}
