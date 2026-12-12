// MARK: - ThemeColor

/// An sRGB colour from a deck's theme, such as `#C9A227`.
///
/// It is a value, not a SwiftUI colour: `TarotCore` imports Foundation only
/// (ARCH-3), and checks theme contrast with these values (ADR-0014).
/// A feature copies its channels into DesignSystem's `DeckTint`, which turns
/// them into a colour to draw with: DesignSystem cannot see TarotCore.
public struct ThemeColor: Hashable, Sendable {
  /// The red component, from 0 to 255.
  public let red: UInt8

  /// The green component, from 0 to 255.
  public let green: UInt8

  /// The blue component, from 0 to 255.
  public let blue: UInt8
}

extension ThemeColor {
  /// Reads `#RRGGBB`, with hexadecimal digits in either case.
  init(hex: String) throws(DeckDecodingError) {
    let digits = hex.dropFirst()
    let values = digits.compactMap { $0.isASCII ? $0.hexDigitValue : nil }
    guard hex.first == "#", digits.count == 6, values.count == 6 else {
      throw .invalidColor(hex)
    }

    self.init(
      red: UInt8(values[0] * 16 + values[1]),
      green: UInt8(values[2] * 16 + values[3]),
      blue: UInt8(values[4] * 16 + values[5]),
    )
  }
}
