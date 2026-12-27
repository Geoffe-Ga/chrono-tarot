import Testing
@testable import TarotCore

struct ContrastTests {
  // MARK: Internal

  @Test
  func `white against black is 21 to 1, in either order`() {
    #expect(Contrast.ratio(Self.white, Self.black) == 21)
    #expect(Contrast.ratio(Self.black, Self.white) == 21)
  }

  @Test
  func `a colour against itself is 1 to 1`() {
    let violet = ThemeColor(red: 0x7B, green: 0x5C, blue: 0xD6)
    #expect(Contrast.ratio(violet, violet) == 1)
  }

  @Test(arguments: [
    (ThemeColor(red: 0x7B, green: 0x5C, blue: 0xD6), ThemeColor(red: 0x2A, green: 0x1B, blue: 0x5E), 3.07),
    (ThemeColor(red: 0xC9, green: 0xA2, blue: 0x27), ThemeColor(red: 0x2A, green: 0x1B, blue: 0x5E), 6.13),
    (ThemeColor(red: 0x7B, green: 0x5C, blue: 0xD6), ThemeColor(red: 0xC9, green: 0xA2, blue: 0x27), 2.00),
    (ThemeColor(red: 0x77, green: 0x77, blue: 0x77), Self.white, 4.48),
  ])
  func `ratios match the WCAG 2 formula to two decimal places`(
    first: ThemeColor,
    second: ThemeColor,
    expected: Double,
  ) {
    #expect(abs(Contrast.ratio(first, second) - expected) < 0.005)
  }

  @Test
  func `a dark channel uses the linear part of the sRGB curve`() {
    let nearBlack = ThemeColor(red: 10, green: 10, blue: 10)
    #expect(abs(Contrast.relativeLuminance(nearBlack) - 10.0 / 255 / 12.92) < 1e-12)
  }

  @Test
  func `the accent must reach 3 to 1 against each gradient stop`() {
    #expect(Contrast.minimumAccentRatio == 3)
  }

  @Test
  func `exactly 3 to 1 meets the minimum, and the next ratio below it falls short`() {
    #expect(!Contrast.isBelowAccentMinimum(3))
    #expect(Contrast.isBelowAccentMinimum(3.0.nextDown))
  }

  @Test
  func `text on a theme colour must reach 4.5 to 1`() {
    #expect(Contrast.minimumTextRatio == 4.5)
  }

  @Test
  func `dark text goes on a light colour, and light text on a dark one`() {
    #expect(Contrast.readableShade(on: ThemeColor(red: 0xC9, green: 0xA2, blue: 0x27)) == .dark)
    #expect(Contrast.readableShade(on: ThemeColor(red: 0x2A, green: 0x1B, blue: 0x5E)) == .light)
    #expect(Contrast.readableShade(on: Self.white) == .dark)
    #expect(Contrast.readableShade(on: Self.black) == .light)
  }

  @Test
  func `white and black text have the ratios of white and black`() {
    #expect(Contrast.ratio(of: .light, on: Self.black) == 21)
    #expect(Contrast.ratio(of: .dark, on: Self.white) == 21)
    let grey = ThemeColor(red: 0x77, green: 0x77, blue: 0x77)
    #expect(Contrast.ratio(of: .light, on: grey) == Contrast.ratio(grey, Self.white))
    #expect(Contrast.ratio(of: .dark, on: grey) == Contrast.ratio(grey, Self.black))
  }

  /// Whichever of white and black reads better reaches 4.5:1 on any colour,
  /// so the shade chosen for any deck's accent is legible (A11Y-3). The
  /// worst case is a colour whose luminance sits where the two ratios meet.
  @Test
  func `the readable shade reaches 4.5 to 1 on every colour`() {
    let steps = stride(from: 0, through: 255, by: 15).map(UInt8.init)
    for red in steps {
      for green in steps {
        for blue in steps {
          let color = ThemeColor(red: red, green: green, blue: blue)
          let ratio = Contrast.ratio(of: Contrast.readableShade(on: color), on: color)
          #expect(ratio >= Contrast.minimumTextRatio, "\(color) reaches only \(ratio)")
        }
      }
    }
  }

  @Test
  func `the readable shade is the one with the higher ratio`() {
    for value in UInt8.min ... UInt8.max {
      let grey = ThemeColor(red: value, green: value, blue: value)
      let shade = Contrast.readableShade(on: grey)
      let other: Contrast.TextShade = shade == .light ? .dark : .light
      #expect(Contrast.ratio(of: shade, on: grey) >= Contrast.ratio(of: other, on: grey), "grey \(value)")
    }
  }

  // MARK: Private

  private static let white = ThemeColor(red: 255, green: 255, blue: 255)
  private static let black = ThemeColor(red: 0, green: 0, blue: 0)
}
