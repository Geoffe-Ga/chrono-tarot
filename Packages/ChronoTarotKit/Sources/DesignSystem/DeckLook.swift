public import SwiftUI

// MARK: - DeckLook

/// The colours the interface wears for a deck (DS-6, docs/adr/0040). One
/// value, handed down in the environment, so every area changes together.
///
/// DesignSystem cannot see a deck's manifest (docs/SPEC.md 9.2), so a feature
/// makes the look from the colours TarotCore derives, which text can be read
/// on.
public struct DeckLook: Hashable, Sendable {
  // MARK: Lifecycle

  /// A look in these colours.
  public init(tint: DeckTint, onTint: OrbForeground, backdrop: [DeckTint], surface: DeckTint) {
    self.tint = tint
    self.onTint = onTint
    self.backdrop = backdrop
    self.surface = surface
  }

  // MARK: Public

  /// Controls and highlights.
  public let tint: DeckTint

  /// Text and glyphs on ``tint``.
  public let onTint: OrbForeground

  /// The stops of the gradient behind Draw. Words on them are
  /// ``Palette/onDeck`` or ``Palette/onDeckSecondary``.
  public let backdrop: [DeckTint]

  /// The ground of a small surface, such as a keyword chip.
  public let surface: DeckTint
}

public extension EnvironmentValues {
  /// The look of the deck the interface wears, or `nil` before one is read,
  /// when everything wears the system's colours.
  @Entry var deckLook: DeckLook?
}

public extension View {
  /// Dresses this view and everything in it in `look`: its tint, and the
  /// look itself for the views that draw with it.
  ///
  /// A view that presents a sheet applies this inside its `sheet`, and
  /// `.tint(nil)` outside it. The system fills the sheet's close button with
  /// the presenter's tint and keeps its cross white, which cannot be read on
  /// a light one (docs/adr/0040).
  func deckLook(_ look: DeckLook?) -> some View {
    environment(\.deckLook, look).tint(look?.tint.color)
  }
}

#Preview("Gold and teal") {
  let gold = DeckLook(
    tint: DeckTint(red: 0xC9, green: 0xA2, blue: 0x27),
    onTint: .dark,
    backdrop: [DeckTint(red: 0x1B, green: 0x10, blue: 0x30), DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A)],
    surface: DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A),
  )
  let teal = DeckLook(
    tint: DeckTint(red: 0x7F, green: 0xD1, blue: 0xC7),
    onTint: .dark,
    backdrop: [DeckTint(red: 0x0B, green: 0x1F, blue: 0x1E), DeckTint(red: 0x1B, green: 0x45, blue: 0x42)],
    surface: DeckTint(red: 0x1B, green: 0x45, blue: 0x42),
  )
  TabView {
    ForEach([gold, teal], id: \.self) { look in
      VStack {
        KeywordChips(keywords: ["union", "choice"])
        Toggle(isOn: .constant(true)) { Text(verbatim: "Reversals") }
        Button {
          // The preview does nothing.
        } label: {
          Text(verbatim: "Done").deckLabel(on: .backdrop)
        }
      }
      .background { DeckGradient(stops: look.backdrop) }
      .deckLook(look)
    }
  }
}
