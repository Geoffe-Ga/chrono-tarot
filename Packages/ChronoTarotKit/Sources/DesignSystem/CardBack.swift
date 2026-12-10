public import SwiftUI

/// The back of a card: the same neutral back for every deck, drawn from
/// tokens (owner ruling on #27). Packs carry no back art (docs/SPEC.md 8.3).
public struct CardBack: View {
  // MARK: Lifecycle

  /// A back framed at `aspectRatio` (width over height).
  public init(aspectRatio: Double) {
    self.aspectRatio = aspectRatio
  }

  // MARK: Public

  public var body: some View {
    ZStack {
      Palette.cardBack
      Rectangle()
        .strokeBorder(Palette.cardBackEdge, lineWidth: Spacing.small / 2)
        .padding(Spacing.medium)
      Image(systemName: "sparkles")
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.cardBackEdge)
    }
    .cardFrame(aspectRatio: aspectRatio)
    .accessibilityHidden(true)
  }

  // MARK: Private

  private let aspectRatio: Double
}
