// MARK: - InterfaceColors

/// The colours the interface wears for a deck: its theme's, moved no further
/// than text needs to be read on them (A11Y-3, DS-6, docs/adr/0040).
///
/// A manifest is checked only for its accent against its gradient, at 3:1
/// (ADR-0014). That says nothing of words laid on either, so the gradient is
/// darkened to ``maximumBackdropLuminance`` and the accent lightened to
/// ``minimumTintLuminance``, each by the smallest step that gets there. A
/// colour already within its limit is not changed. Black and white meet the
/// two limits, so every theme has an answer.
public struct InterfaceColors: Hashable, Sendable {
  // MARK: Lifecycle

  /// The interface's colours for a deck in `theme`.
  public init(_ theme: DeckTheme) {
    let accent = Self.lightened(theme.accent)
    let stops = theme.gradient.map(Self.darkened)
    self.tint = accent
    self.onTint = Contrast.readableShade(on: accent)
    self.backdrop = stops
    self.surface = stops.reduce(Self.black) { lightest, stop in
      Contrast.relativeLuminance(stop) > Contrast.relativeLuminance(lightest) ? stop : lightest
    }
  }

  // MARK: Public

  /// The colour of controls and highlights: the accent, light enough to read
  /// on a dark ground.
  public let tint: ThemeColor

  /// The shade of text and glyphs on ``tint``.
  public let onTint: Contrast.TextShade

  /// The gradient's stops, in order, each dark enough for light words.
  public let backdrop: [ThemeColor]

  /// The ground of a small surface, such as a keyword chip: the lightest
  /// backdrop colour.
  public let surface: ThemeColor

  // MARK: Internal

  /// The most luminance a backdrop colour has. White on it reaches 9.5:1,
  /// and the warning orange 4.6:1.
  static let maximumBackdropLuminance = 0.06

  /// The least luminance the tint has. It reaches 3:1 on any backdrop colour,
  /// and black on it reaches 6.8:1.
  static let minimumTintLuminance = 0.29

  // MARK: Private

  /// A channel's full value, which is also the number of steps from any
  /// colour to black or to white.
  private static let full = 255

  private static let black = ThemeColor(red: 0, green: 0, blue: 0)

  /// `color`, scaled towards black by the smallest step that meets the limit.
  /// The last step is black itself, so there always is one.
  private static func darkened(_ color: ThemeColor) -> ThemeColor {
    var step = 0
    var result = color
    while Contrast.relativeLuminance(result) > maximumBackdropLuminance {
      step += 1
      result = color.mapChannels { $0 * (full - step) / full }
    }
    return result
  }

  /// `color`, mixed towards white by the smallest step that meets the limit.
  /// Each channel rounds up, so the last step is white itself.
  private static func lightened(_ color: ThemeColor) -> ThemeColor {
    var step = 0
    var result = color
    while Contrast.relativeLuminance(result) < minimumTintLuminance {
      step += 1
      result = color.mapChannels { $0 + ((full - $0) * step + full - 1) / full }
    }
    return result
  }
}

private extension ThemeColor {
  /// The colour whose channels are this one's, each put through `transform`.
  func mapChannels(_ transform: (Int) -> Int) -> ThemeColor {
    ThemeColor(
      red: UInt8(transform(Int(red))),
      green: UInt8(transform(Int(green))),
      blue: UInt8(transform(Int(blue))),
    )
  }
}
