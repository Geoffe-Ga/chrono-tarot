import SwiftUI

/// The art `loader` decodes, filling the frame it is given.
struct CardArt: View {
  // MARK: Internal

  let imageURL: URL

  /// Decodes and keeps the art. It belongs to a view above this one, so the
  /// art outlives this view's identity.
  let loader: CardArtLoader

  /// Whether this view asks `loader` to decode. A second view of the same
  /// art, such as the reversed layer of a cross-fading flip, only shows
  /// what the first one decoded, so the art is never decoded twice at once.
  var decodes = true

  var body: some View {
    GeometryReader { proxy in
      art
        .frame(width: proxy.size.width, height: proxy.size.height)
        .task(id: Self.pixelSize(of: proxy.size, scale: displayScale)) {
          guard decodes else {
            return
          }

          await loader.load(imageURL, maxPixelSize: Self.pixelSize(of: proxy.size, scale: displayScale))
        }
    }
    .accessibilityHidden(true)
  }

  // MARK: Private

  @Environment(\.displayScale) private var displayScale

  @ViewBuilder
  private var art: some View {
    switch loader.art {
    case .loading:
      Palette.cardPlaceholder

    case let .decoded(image):
      Image(decorative: image.cgImage, scale: displayScale)
        .resizable()
        .scaledToFill()

    case .failed:
      ZStack {
        Palette.cardPlaceholder
        Image(systemName: "photo")
          .font(Typography.cardTitle)
          .foregroundStyle(Palette.cardBackEdge)
          .accessibilityHidden(true)
      }
    }
  }

  /// The longer side of `size` in pixels at `scale`.
  private static func pixelSize(of size: CGSize, scale: Double) -> Int {
    Int((max(size.width, size.height) * scale).rounded(.up))
  }
}
