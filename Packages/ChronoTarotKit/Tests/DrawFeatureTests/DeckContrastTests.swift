import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem
@testable import DrawFeature
@testable import TarotCore

/// The fixed colours laid on a deck's colours read on the lightest backdrop
/// any deck can have (A11Y-3, docs/adr/0040). It is tested here because
/// DesignSystem holds the colours and cannot see TarotCore, which holds the
/// limit and the formula.
@MainActor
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

  /// A notice over the card lies on the scrim, over whatever the card's art
  /// is. White art is the worst there can be: anything darker under the scrim
  /// gives light words more contrast (re: #58).
  @Test(arguments: [("onDeck", Palette.onDeck), ("warning", Palette.warning)])
  func `words read at 4.5 to 1 on the scrim over white art`(name: String, color: Color) {
    let ratio = Contrast.ratio(Self.channels(of: color), Self.over(white: Palette.scrim))
    #expect(ratio >= Contrast.minimumTextRatio, "\(name) reaches \(ratio)")
  }

  /// The words over the card are in the tokens the test above measures, and
  /// not in the system's semantic colours, which have no ratio to compute.
  @Test
  func `everything on the scrim wears a colour that is measured on it`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/CardOverlay.swift")
    #expect(!lines.contains { $0.contains("Palette.primaryText") || $0.contains("Palette.secondaryText") })
    let notice = try #require(Repository.block(startingWith: "private func cardNotice(", in: lines))
    #expect(notice.contains(".foregroundStyle(Palette.onDeck)"))
    #expect(lines.contains(".foregroundStyle(Palette.onDeck, Palette.scrim)"), "the info button's symbol")
  }

  // MARK: Private

  /// What `cover`, a colour seen through, makes of a white ground, mixed in
  /// sRGB as the screen mixes it.
  private static func over(white cover: Color) -> ThemeColor {
    let resolved = cover.resolve(in: EnvironmentValues())
    let share = resolved.opacity
    func channel(_ value: Float) -> UInt8 {
      UInt8(((value * share + 1 - share) * 255).rounded())
    }
    return ThemeColor(red: channel(resolved.red), green: channel(resolved.green), blue: channel(resolved.blue))
  }

  /// A fixed colour's sRGB channels.
  private static func channels(of color: Color) -> ThemeColor {
    let resolved = color.resolve(in: EnvironmentValues())
    func channel(_ value: Float) -> UInt8 {
      UInt8((value * 255).rounded())
    }
    return ThemeColor(red: channel(resolved.red), green: channel(resolved.green), blue: channel(resolved.blue))
  }
}
