import SwiftUI

/// What fills a card's frame when its art is not on show: the deck's
/// gradient when its colours are known, otherwise the neutral placeholder
/// colour, with an emblem when the art cannot be shown at all (FR-JRN-10).
/// The deck's colours arrive as ``DeckTint``s, the one way a deck's colour
/// reaches DesignSystem (ADR-0014).
struct CardPlaceholder: View {
  /// How the placeholder is filled.
  enum Fill: Equatable {
    /// The neutral placeholder colour, ``Palette/cardPlaceholder``.
    case neutral

    /// A gradient from the first tint at the top to the last at the foot.
    case gradient([DeckTint])
  }

  /// The deck's colours, top to bottom; empty when they are not known.
  let tint: [DeckTint]

  /// Whether the placeholder carries the emblem of art that cannot be
  /// shown, rather than art that is still on its way.
  let showsEmblem: Bool

  var body: some View {
    ZStack {
      switch Self.fill(for: tint) {
      case .neutral:
        Palette.cardPlaceholder

      case let .gradient(stops):
        LinearGradient(colors: stops.map(\.color), startPoint: .top, endPoint: .bottom)
      }
      if showsEmblem {
        Image(systemName: "photo")
          .font(Typography.cardTitle)
          .foregroundStyle(Palette.cardBackEdge)
          .accessibilityHidden(true)
      }
    }
  }

  /// The fill for a deck whose colours are `tint`: its gradient, or the
  /// neutral colour when no colour is known.
  nonisolated static func fill(for tint: [DeckTint]) -> Fill {
    tint.isEmpty ? .neutral : .gradient(tint)
  }
}
