import DesignSystem
import SwiftUI
import Testing
@testable import TarotCore

/// The fixed colours laid on a deck's colours read on the lightest backdrop
/// any deck can have (A11Y-3, docs/adr/0040). It is tested here because
/// DesignSystem holds the colours and cannot see TarotCore, which holds the
/// limit and the formula.
struct DeckContrastTests {
  // MARK: Internal

  @Test(arguments: [
    ("onDeck", Palette.onDeck, 9.5),
    ("onDeckSecondary", Palette.onDeckSecondary, 5.9),
    ("warning", Palette.warning, 4.6),
  ])
  func `words read at 4.5 to 1 on the lightest backdrop`(name: String, color: Color, expected: Double) {
    let ratio = Contrast.ratio(Self.channels(of: color), Self.lightest)
    #expect(ratio >= Contrast.minimumTextRatio, "\(name)")
    #expect(ratio >= expected, "\(name)")
  }

  @Test
  func `words read on a chip before a deck is known`() {
    let ratio = Contrast.ratio(Self.channels(of: Palette.onDeck), Self.channels(of: Palette.chipFill))
    #expect(ratio >= Contrast.minimumTextRatio)
  }

  // MARK: Private

  /// The lightest backdrop: what white is darkened to.
  private static let lightest = InterfaceColors(DeckTheme(
    accent: ThemeColor(red: 0, green: 0, blue: 0),
    gradient: [ThemeColor(red: 255, green: 255, blue: 255)],
  )).surface

  /// A fixed colour's sRGB channels.
  private static func channels(of color: Color) -> ThemeColor {
    let resolved = color.resolve(in: EnvironmentValues())
    func channel(_ value: Float) -> UInt8 {
      UInt8((value * 255).rounded())
    }
    return ThemeColor(red: channel(resolved.red), green: channel(resolved.green), blue: channel(resolved.blue))
  }
}
