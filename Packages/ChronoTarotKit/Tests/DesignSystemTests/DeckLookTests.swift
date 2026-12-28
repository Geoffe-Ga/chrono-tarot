import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// The deck's look in the environment (DS-6, docs/adr/0040): it reaches the
/// views under it with the tint, chips and button labels wear it, and with
/// no look everything is left to the system.
@MainActor
struct DeckLookTests {
  // MARK: Internal

  /// What every test here reads by: the middle, not a corner or an average,
  /// in the sRGB values the colour was made from.
  @Test
  func `the colour in the middle of a view is read as it was given`() {
    let view = ZStack {
      Palette.onDeck
      Self.look.tint.color.frame(width: 6, height: 6)
    }
    #expect(Rendered.middleColor(of: view) == Self.tint)
    #expect(Rendered.middleColor(of: EmptyView()).isEmpty)
  }

  @Test
  func `the look reaches a view nested under it, and no look takes it away`() {
    let nested = VStack { ZStack { LookProbe() } }
    #expect(Rendered.middleColor(of: nested) == Self.white, "none by default")
    #expect(Rendered.middleColor(of: nested.deckLook(Self.look)) == Self.surface)
    #expect(Rendered.middleColor(of: nested.deckLook(nil).deckLook(Self.look)) == Self.white)
    #expect(EnvironmentValues().deckLook == nil)
  }

  @Test
  func `the look sets the tint, and no look puts the system's back`() {
    let tinted = Rectangle().fill(.tint)
    #expect(Rendered.middleColor(of: tinted.deckLook(Self.look)) == Self.tint)
    let cleared = Rendered.middleColor(of: tinted.deckLook(nil).deckLook(Self.look))
    #expect(cleared == Rendered.middleColor(of: tinted))
    #expect(cleared != Self.tint)
  }

  @Test
  func `an opaque chip is filled with the look's surface, and is neutral without a look`() {
    let chip = Color.clear.modifier(ChipSurface(finish: .opaque(edge: .orb)))
    #expect(Rendered.middleColor(of: chip.deckLook(Self.look)) == Self.surface)
    #expect(Rendered.middleColor(of: chip) == Rendered.middleColor(of: Palette.chipFill))
  }

  /// Glass is not drawn on the Mac host, so its tint is pinned in the source.
  @Test
  func `a glass chip is tinted with the look's surface`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/Glass/ChipSurface.swift")
    #expect(lines.contains("content.glassEffect(.regular.tint(look?.surface.color), in: .capsule)"))
  }

  @Test
  func `a label takes the colour that reads on its ground`() {
    let label = Rectangle()
    #expect(Rendered.middleColor(of: label.deckLabel(on: .tint).deckLook(Self.look)) == [0, 0, 0])
    #expect(Rendered.middleColor(of: label.deckLabel(on: .backdrop).deckLook(Self.look)) == Self.white)
    let dark = DeckLook(tint: Self.look.surface, onTint: .light, backdrop: [], surface: Self.look.surface)
    #expect(DeckLabel.color(on: .tint, look: dark, isEnabled: true) == OrbForeground.light.color)
  }

  /// A disabled button's label says it is disabled, and before a deck is
  /// read a button has the system's ground.
  @Test(arguments: [DeckLabelGround.tint, .backdrop])
  func `a disabled label, or one with no look, is left to the system`(ground: DeckLabelGround) {
    #expect(DeckLabel.color(on: ground, look: Self.look, isEnabled: false) == nil)
    #expect(DeckLabel.color(on: ground, look: nil, isEnabled: true) == nil)
    let red = Rectangle().deckLabel(on: ground).foregroundStyle(Self.look.tint.color)
    let drawn = Rendered.middleColor(of: red.disabled(true).deckLook(Self.look))
    #expect(drawn != [0, 0, 0] && drawn != Self.white, "the colour it was given, not ours")
  }

  /// `MeshGradient` curves its colours by default, and a curve may pass
  /// outside the two colours it joins (docs/adr/0040).
  @Test
  func `the gradient mixes its stops in straight lines`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/Glass/DeckGradient.swift")
    #expect(lines.contains("smoothsColors: false,"))
  }

  // MARK: Private

  private static let white: [UInt8] = [255, 255, 255]
  private static let tint: [UInt8] = [0xC9, 0xA2, 0x27]
  private static let surface: [UInt8] = [0x3B, 0x2A, 0x7A]

  private static let look = DeckLook(
    tint: DeckTint(red: 0xC9, green: 0xA2, blue: 0x27),
    onTint: .dark,
    backdrop: [DeckTint(red: 0x1B, green: 0x10, blue: 0x30)],
    surface: DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A),
  )
}
