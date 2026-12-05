import SwiftUI

/// The decoded art, filling the frame it is given.
struct CardArt: View {
  // MARK: Internal

  /// Where the art stands.
  enum Art {
    /// It is decoding.
    case loading

    /// It decoded.
    case decoded(DecodedCardImage)

    /// It could not be decoded.
    case failed(CardImageError)
  }

  let imageURL: URL

  var body: some View {
    GeometryReader { proxy in
      art
        .frame(width: proxy.size.width, height: proxy.size.height)
        .task(id: Self.pixelSize(of: proxy.size, scale: displayScale)) {
          await decode(maxPixelSize: Self.pixelSize(of: proxy.size, scale: displayScale))
        }
    }
    .accessibilityHidden(true)
  }

  // MARK: Private

  @Environment(\.displayScale) private var displayScale
  @State private var state = Art.loading

  @ViewBuilder
  private var art: some View {
    switch state {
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

  private func decode(maxPixelSize: Int) async {
    guard maxPixelSize > 0 else {
      return
    }

    do {
      state = try await .decoded(CardImageDecoder().decode(imageURL, maxPixelSize: maxPixelSize))
    } catch {
      state = .failed(error)
    }
  }
}
