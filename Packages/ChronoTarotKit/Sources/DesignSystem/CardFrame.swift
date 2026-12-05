import SwiftUI

// MARK: - CardFrame

/// Gives a card its rounded frame: the corner token on watchOS 26, and corners
/// concentric with the display on watchOS 27 (docs/SPEC.md 6.3, ADR-0001).
///
/// `GeometryProxy.concentricCornerRadii` is new in watchOS 27, so its call
/// sits behind two guards (ADR-0017): `#if compiler(>=6.4)`, because the
/// watchOS 26 package tests are built with Xcode 26, whose SDK lacks it, and
/// `#available(watchOS 27, *)`, because the app also runs on watchOS 26. Only
/// CI's watchOS 27 job compiles the guarded branch.
struct CardFrame: ViewModifier {
  // MARK: Internal

  func body(content: Content) -> some View {
    GeometryReader { proxy in
      content
        .frame(width: proxy.size.width, height: proxy.size.height)
        .clipShape(UnevenRoundedRectangle(cornerRadii: Self.radii(in: proxy)))
    }
  }

  // MARK: Private

  /// The token radius at every corner.
  private static let token = RectangleCornerRadii(
    topLeading: Corner.card,
    bottomLeading: Corner.card,
    bottomTrailing: Corner.card,
    topTrailing: Corner.card,
  )

  /// The corners for a card laid out in `proxy`: concentric with the display
  /// where the system knows its shape, never tighter than the token, and the
  /// token everywhere else.
  private static func radii(in proxy: GeometryProxy) -> RectangleCornerRadii {
    #if compiler(>=6.4) && os(watchOS)
    if #available(watchOS 27, *), let concentric = proxy.concentricCornerRadii {
      return RectangleCornerRadii(
        topLeading: max(concentric.topLeading, token.topLeading),
        bottomLeading: max(concentric.bottomLeading, token.bottomLeading),
        bottomTrailing: max(concentric.bottomTrailing, token.bottomTrailing),
        topTrailing: max(concentric.topTrailing, token.topTrailing),
      )
    }
    #endif
    return token
  }
}

extension View {
  /// Frames a card at `aspectRatio` (width over height), as large as fits,
  /// with the card's corners.
  func cardFrame(aspectRatio: Double) -> some View {
    modifier(CardFrame()).aspectRatio(aspectRatio, contentMode: .fit)
  }
}
