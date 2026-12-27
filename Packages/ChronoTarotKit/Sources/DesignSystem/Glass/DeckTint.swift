public import SwiftUI

/// A colour from the active deck's theme, as DesignSystem draws it (DS-6).
///
/// DesignSystem imports SwiftUI only (docs/SPEC.md 9.2), so it cannot see
/// TarotCore's `ThemeColor`. A feature copies a theme colour's channels into
/// this value, and DesignSystem turns it into a colour here, the one place a
/// deck's colour becomes a `Color` (ADR-0014).
public struct DeckTint: Hashable, Sendable {
  // MARK: Lifecycle

  /// The sRGB colour with these 8-bit channels.
  public init(red: UInt8, green: UInt8, blue: UInt8) {
    self.red = red
    self.green = green
    self.blue = blue
  }

  // MARK: Public

  /// The red channel, from 0 to 255.
  public let red: UInt8

  /// The green channel, from 0 to 255.
  public let green: UInt8

  /// The blue channel, from 0 to 255.
  public let blue: UInt8

  /// The colour to draw with.
  public var color: Color {
    Color(.sRGB, red: Self.unit(red), green: Self.unit(green), blue: Self.unit(blue))
  }

  // MARK: Private

  /// An 8-bit channel as a fraction of full.
  private static func unit(_ channel: UInt8) -> Double {
    Double(channel) / Double(UInt8.max)
  }
}
