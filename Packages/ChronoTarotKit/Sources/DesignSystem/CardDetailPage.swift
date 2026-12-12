public import SwiftUI

// MARK: - CardDetailPage

/// The card detail page Draw and Reference share (owner ruling 4 on #27,
/// docs/SPEC.md 6.3): whatever sits above the card, then the card's art
/// beside its heading, then the content below, in one scrolling page.
///
/// The art is sized by ``CardDetailMetrics`` so the first meaning is on
/// screen as the page opens (S1). It extends under the navigation bar or
/// toolbar with `backgroundExtensionEffect()`, and the page's top edge
/// softens the content scrolling under the controls with
/// `scrollEdgeEffectStyle(_:for:)`. Both are new in macOS 26, and the
/// package's tests run on a macOS 15 host, so they apply only where they are
/// available: always on the watch. Glass never touches the art or the text
/// (DS-1).
///
/// The art lies turned a half turn when reversed, and turns over when that
/// changes, or cross-fades with Reduce Motion (``FlippableCardFace``). It is
/// hidden from VoiceOver; the heading reads the card.
public struct CardDetailPage<Top: View, Heading: View, Content: View>: View {
  // MARK: Lifecycle

  /// A page for `art`, with `top` above it, `heading` beside it and `content`
  /// below.
  public init(
    art: CardDetailArt,
    @ViewBuilder top: () -> Top,
    @ViewBuilder heading: () -> Heading,
    @ViewBuilder content: () -> Content,
  ) {
    self.face = FlippableCardFace(imageURL: art.imageURL, aspectRatio: art.aspectRatio, isReversed: art.isReversed)
    self.aspectRatio = art.aspectRatio
    self.top = top()
    self.heading = heading()
    self.content = content()
  }

  // MARK: Public

  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.medium) {
        top
          .onGeometryChange(for: Double.self) { $0.size.height } action: { topHeight = $0 }
        HStack(alignment: .top, spacing: Spacing.medium) {
          artView
          heading
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        content
      }
      .padding(Spacing.small)
    }
    .onGeometryChange(for: Double.self) { proxy in
      CardDetailMetrics.visibleHeight(proxy.size.height, insets: proxy.safeAreaInsets)
    } action: { visibleHeight = $0 }
    .modifier(TopScrollEdge())
  }

  // MARK: Internal

  /// The card's art.
  let face: FlippableCardFace

  // MARK: Private

  @ScaledMetric(relativeTo: .body)
  private var firstLine = CardDetailMetrics.firstMeaningLine

  /// The page's height within its safe area, once measured.
  @State private var visibleHeight: Double?

  /// The height of what sits above the art, once measured.
  @State private var topHeight: Double = 0

  /// The art's width over its height.
  private let aspectRatio: Double
  private let top: Top
  private let heading: Heading
  private let content: Content

  /// The height the art and heading may take, once the page is measured.
  private var budget: Double? {
    visibleHeight.map { height in
      CardDetailMetrics.rowBudget(visibleHeight: height, topHeight: topHeight, firstLine: firstLine)
    }
  }

  /// The art, beside the heading, as wide as the screen's height allows,
  /// extending under the bars above it.
  private var artView: some View {
    face
      .containerRelativeFrame(.horizontal) { width, _ in
        CGFloat(CardDetailMetrics.artWidth(screenWidth: width, budget: budget, aspectRatio: aspectRatio))
      }
      .modifier(BackgroundExtension())
  }
}

public extension CardDetailPage where Top == EmptyView {
  /// A page for `art` with nothing above it.
  init(
    art: CardDetailArt,
    @ViewBuilder heading: () -> Heading,
    @ViewBuilder content: () -> Content,
  ) {
    self.init(art: art) {
      EmptyView()
    } heading: {
      heading()
    } content: {
      content()
    }
  }
}
