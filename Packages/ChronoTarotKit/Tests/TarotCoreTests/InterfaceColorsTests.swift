import Testing
@testable import TarotCore

/// The interface's colours for a deck (docs/adr/0040): text reads on them
/// whatever theme a valid manifest holds, and a theme that already reads is
/// not changed.
struct InterfaceColorsTests {
  // MARK: Internal

  /// A theme and the colours it comes out in, each written `0xRRGGBB`.
  struct Case {
    let accent: Int
    let gradient: [Int]
    let tint: Int
    let backdrop: [Int]
  }

  /// Every colour of a grid over sRGB, as an accent and as a stop: the four
  /// ratios the interface relies on (A11Y-3, WCAG 1.4.3 and 1.4.11).
  @Test
  func `words read on every backdrop and on every tint, and any tint shows on any backdrop`() throws {
    let all = Self.grid.map { Self.colors(accent: $0, gradient: [$0]) }
    let onBackdrop = try #require(all.map { Contrast.ratio(of: .light, on: $0.surface) }.min())
    let onTint = try #require(all.map { Contrast.ratio(of: $0.onTint, on: $0.tint) }.min())
    #expect(onBackdrop >= Contrast.minimumTextRatio)
    #expect(onTint >= Contrast.minimumTextRatio)
    let darkestTint = try #require(all.map { Contrast.relativeLuminance($0.tint) }.min())
    let lightestBackdrop = try #require(all.map { Contrast.relativeLuminance($0.surface) }.max())
    #expect(darkestTint >= 0.29)
    #expect(lightestBackdrop <= 0.06)
    #expect((darkestTint + 0.05) / (lightestBackdrop + 0.05) >= Contrast.minimumAccentRatio)
  }

  @Test
  func `the glyph on a tint is always black`() {
    #expect(Self.grid.allSatisfy { Self.colors(accent: $0, gradient: [Self.black]).onTint == .dark })
  }

  @Test
  func `a colour within its limit is not changed, and any other is`() {
    let wrongTints = Self.grid.filter { color in
      let isKept = Self.colors(accent: color, gradient: [color]).tint == color
      return isKept != (Contrast.relativeLuminance(color) >= 0.29)
    }
    let wrongStops = Self.grid.filter { color in
      let isKept = Self.colors(accent: color, gradient: [color]).backdrop == [color]
      return isKept != (Contrast.relativeLuminance(color) <= 0.06)
    }
    #expect(wrongTints.isEmpty)
    #expect(wrongStops.isEmpty)
  }

  /// Greys, whose steps are easy to see: every grey that must move lands on
  /// the last one within the limit, and the next one misses it.
  @Test
  func `a colour moves by the smallest step that meets its limit`() {
    let greys = (UInt8.min ... UInt8.max).map(Self.grey)
    let tints = greys.map { Self.colors(accent: $0, gradient: [$0]).tint }
    let stops = greys.map { Self.colors(accent: $0, gradient: [$0]).surface }
    #expect(tints == greys.map { $0.red < 0x93 ? Self.grey(0x93) : $0 })
    #expect(stops == greys.map { $0.red > 0x45 ? Self.grey(0x45) : $0 })
    #expect(Contrast.relativeLuminance(Self.grey(0x92)) < 0.29)
    #expect(Contrast.relativeLuminance(Self.grey(0x46)) > 0.06)
  }

  @Test
  func `the stops keep their number and order, and the surface is the lightest of them`() {
    let stops = [Self.grey(10), Self.grey(60), Self.grey(30), Self.grey(0)]
    let colors = Self.colors(accent: Self.white, gradient: stops)
    #expect(colors.backdrop == stops)
    #expect(colors.surface == Self.grey(60))
  }

  /// The gradient is drawn as straight mixes of its stops, and no mix of two
  /// colours within the limit is lighter than it.
  @Test
  func `words read between two stops as they do on them`() {
    let backdrops = Self.grid.map { Self.colors(accent: Self.white, gradient: [$0]).surface }
    let mixes = zip(backdrops, backdrops.reversed()).flatMap { first, second in
      (0 ... 8).map { Contrast.relativeLuminance(Self.mix(first, second, eighths: $0)) }
    }
    #expect(mixes.allSatisfy { $0 <= 0.06 })
  }

  /// Themes the manifest check passes, or once held, that words could not be
  /// read on.
  @Test(arguments: readableCases)
  func `a theme comes out in readable colours`(_ expected: Case) {
    let colors = Self.colors(accent: Self.color(expected.accent), gradient: expected.gradient.map(Self.color))
    #expect(colors.tint == Self.color(expected.tint))
    #expect(colors.backdrop == expected.backdrop.map(Self.color))
  }

  // MARK: Private

  /// Typed, and not written in the attribute: CI's compilers give up on
  /// working out the type of so many bare literals there.
  private static let readableCases: [Case] = [
    // The spec's first example, a violet accent.
    Case(accent: 0x7B5CD6, gradient: [0x2A1B5E], tint: 0x9C85E1, backdrop: [0x2A1B5E]),
    // Dark sepia on cream: valid at 3:1.
    Case(accent: 0x5A3E00, gradient: [0xF5E6C8], tint: 0xA2926E, backdrop: [0x49453C]),
    // Gold and teal, the two development packs: unchanged.
    Case(
      accent: 0xC9A227,
      gradient: [0x1B1030, 0x2A1B5E, 0x3B2A7A],
      tint: 0xC9A227,
      backdrop: [0x1B1030, 0x2A1B5E, 0x3B2A7A],
    ),
    Case(
      accent: 0x7FD1C7,
      gradient: [0x0B1F1E, 0x12302E, 0x1B4542],
      tint: 0x7FD1C7,
      backdrop: [0x0B1F1E, 0x12302E, 0x1B4542],
    ),
    // Black on white, and a grey between black and white.
    Case(accent: 0x000000, gradient: [0xFFFFFF], tint: 0x939393, backdrop: [0x454545]),
    Case(accent: 0x777777, gradient: [0x000000, 0xFFFFFF], tint: 0x939393, backdrop: [0x000000, 0x454545]),
    // Each a single step outside its limit.
    Case(accent: 0x0097F5, gradient: [0x0003EA], tint: 0x0198F6, backdrop: [0x0002E9]),
  ]

  private static let white = grey(255)
  private static let black = grey(0)

  /// 5,832 colours, evenly spread over sRGB.
  private static let grid: [ThemeColor] = {
    let steps = stride(from: 0, through: 255, by: 15).map(UInt8.init)
    return steps.flatMap { red in
      steps.flatMap { green in steps.map { ThemeColor(red: red, green: green, blue: $0) } }
    }
  }()

  private static func colors(accent: ThemeColor, gradient: [ThemeColor]) -> InterfaceColors {
    InterfaceColors(DeckTheme(accent: accent, gradient: gradient))
  }

  private static func grey(_ value: UInt8) -> ThemeColor {
    ThemeColor(red: value, green: value, blue: value)
  }

  /// The colour written `0xRRGGBB`.
  private static func color(_ hex: Int) -> ThemeColor {
    ThemeColor(red: UInt8(hex >> 16 & 0xFF), green: UInt8(hex >> 8 & 0xFF), blue: UInt8(hex & 0xFF))
  }

  /// `first` and `second` mixed, channel by channel, as a gradient mixes them.
  private static func mix(_ first: ThemeColor, _ second: ThemeColor, eighths: Int) -> ThemeColor {
    func channel(_ one: UInt8, _ two: UInt8) -> UInt8 {
      UInt8((Int(one) * (8 - eighths) + Int(two) * eighths) / 8)
    }
    return ThemeColor(
      red: channel(first.red, second.red),
      green: channel(first.green, second.green),
      blue: channel(first.blue, second.blue),
    )
  }
}
