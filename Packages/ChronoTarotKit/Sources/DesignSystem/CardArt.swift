import SwiftUI

/// The art `loader` decodes, filling the frame it is given, or a placeholder
/// in `tint` while it decodes, if it cannot be decoded, or when there is no
/// art to decode.
struct CardArt: View {
  // MARK: Internal

  /// The file of the art, or `nil` when there is none to show.
  let imageURL: URL?

  /// Decodes and keeps the art. It belongs to a view above this one, so the
  /// art outlives this view's identity.
  let loader: CardArtLoader

  /// Whether this view asks `loader` to decode. A second view of the same
  /// art, such as the reversed layer of a cross-fading flip, only shows
  /// what the first one decoded, so the art is never decoded twice at once.
  var decodes = true

  /// The deck's colours, which fill the placeholder; empty for the neutral
  /// placeholder colour.
  var tint: [DeckTint] = []

  /// Whether the art is gone, so that with no file the placeholder carries
  /// the emblem of art that cannot be shown. Without it, no file means art
  /// still on its way.
  var isUnavailable = false

  var body: some View {
    GeometryReader { proxy in
      let size = Self.pixelSize(of: proxy.size, scale: displayScale)
      art
        .frame(width: proxy.size.width, height: proxy.size.height)
        // Keyed on the file too, so art that arrives after its placeholder
        // is decoded.
        .task(id: Request(url: imageURL, maxPixelSize: size)) {
          await Self.load(imageURL, into: loader, decodes: decodes, maxPixelSize: size)
        }
    }
    .accessibilityHidden(true)
  }

  /// Asks `loader` to decode the art at `imageURL` no larger than
  /// `maxPixelSize` pixels, if this is the view that `decodes` and there is a
  /// file to decode. The step the view's task takes, apart from the view, so
  /// it can be tested without rendering.
  static func load(_ imageURL: URL?, into loader: CardArtLoader, decodes: Bool, maxPixelSize: Int) async {
    guard decodes, let imageURL else {
      return
    }

    await loader.load(imageURL, maxPixelSize: maxPixelSize)
  }

  // MARK: Private

  /// One decode the view asks for.
  private struct Request: Equatable {
    let url: URL?
    let maxPixelSize: Int
  }

  @Environment(\.displayScale) private var displayScale

  @ViewBuilder
  private var art: some View {
    if imageURL == nil {
      CardPlaceholder(tint: tint, showsEmblem: isUnavailable)
    } else {
      switch loader.art {
      case .loading:
        CardPlaceholder(tint: tint, showsEmblem: false)

      case let .decoded(image):
        Image(decorative: image.cgImage, scale: displayScale)
          .resizable()
          .scaledToFill()

      case .failed:
        CardPlaceholder(tint: tint, showsEmblem: true)
      }
    }
  }

  /// The longer side of `size` in pixels at `scale`.
  private static func pixelSize(of size: CGSize, scale: Double) -> Int {
    Int((max(size.width, size.height) * scale).rounded(.up))
  }
}
