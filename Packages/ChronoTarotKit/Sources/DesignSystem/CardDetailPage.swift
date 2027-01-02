public import SwiftUI

// MARK: - CardDetailPage

/// The card detail page Draw and Reference share (owner ruling 4 on #27,
/// docs/SPEC.md 6.3): the card's art beside its heading, then the content
/// below, in one scrolling page.
///
/// The art and heading share a row sized by ``CardDetailMetrics`` from the
/// page's measured safe height, so the first meaning is on screen as the
/// page opens on every watch watchOS 26 runs on (S1, owner ruling on #36,
/// 2026-12-12). Nothing sits above the art: Draw's Done sits at the foot of
/// its content, and Reference's Flip in the toolbar. The art extends under
/// the navigation bar or toolbar with `backgroundExtensionEffect()`, and the
/// page's top edge softens the content scrolling under the controls with
/// `scrollEdgeEffectStyle(_:for:)`. Both are new in macOS 26, and the
/// package's tests run on a macOS 15 host, so they apply only where they are
/// available: always on the watch. Glass never touches the art or the text
/// (DS-1).
///
/// The art lies turned a half turn when reversed, and turns over when that
/// changes, or cross-fades with Reduce Motion (``FlippableCardFace``). A tap
/// opens it at the full width of the screen in a sheet (``FullWidthCard``),
/// whether the page itself is in a sheet, as Draw's is, or pushed. To
/// VoiceOver it is that button; the heading reads the card. Art that is gone shows
/// a placeholder in its place, which VoiceOver reads as gone
/// (``CardDetailArt/placeholder(aspectRatio:isReversed:tint:unavailableLabel:)``).
public struct CardDetailPage<Heading: View, Content: View>: View {
  // MARK: Lifecycle

  /// A page for `art`, which opens at full width as `enlargement` says, with
  /// `heading` beside it and `content` below.
  public init(
    art: CardDetailArt,
    enlargement: CardArtEnlargement,
    @ViewBuilder heading: () -> Heading,
    @ViewBuilder content: () -> Content,
  ) {
    self.face = FlippableCardFace(art: art, opening: enlargement.opening)
    self.art = art
    self.enlargement = enlargement
    self.aspectRatio = art.aspectRatio
    self.heading = heading()
    self.content = content()
  }

  // MARK: Public

  public var body: some View {
    ScrollView {
      CardDetailColumn(
        face: face,
        aspectRatio: aspectRatio,
        visibleHeight: visibleHeight,
        firstLine: firstLine,
        heading: heading,
        content: content,
      )
    }
    .onGeometryChange(for: Double.self) { proxy in
      CardDetailMetrics.visibleHeight(proxy.size.height, insets: proxy.safeAreaInsets)
    } action: { visibleHeight = $0 }
    .modifier(TopScrollEdge())
    // The page's own tint again, inside the sheet's presenter, so it can be
    // cleared outside it and the close button stay the system's
    // (docs/adr/0040).
    .deckLook(look)
    .sheet(isPresented: enlargement.$isOpen) {
      FullWidthCard(art: art, label: enlargement.cardLabel).deckLook(look).sheetGround(look)
    }
    .tint(nil)
  }

  // MARK: Internal

  /// The card's art.
  let face: FlippableCardFace

  // MARK: Private

  /// The page's height within its safe area, once measured.
  @State private var visibleHeight: Double?

  @Environment(\.deckLook) private var look

  /// The first meaning's heading and first line, at the wearer's text size.
  /// The column takes it as a value, so a test can give it the base size
  /// whatever size the host draws text at.
  @ScaledMetric(relativeTo: .body)
  private var firstLine = CardDetailMetrics.firstMeaningLine

  private let art: CardDetailArt
  private let enlargement: CardArtEnlargement

  /// The art's width over its height.
  private let aspectRatio: Double
  private let heading: Heading
  private let content: Content
}
