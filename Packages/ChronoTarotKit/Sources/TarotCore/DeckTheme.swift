// MARK: - DeckTheme

/// A deck's colours: the accent, and the gradient the accent sits on.
public struct DeckTheme: Hashable, Sendable {
  /// The colour for controls and highlights.
  public let accent: ThemeColor

  /// The background gradient's stops, in order; at least one.
  public let gradient: [ThemeColor]
}

extension DeckTheme {
  init(_ object: StrictObject) throws {
    try object.rejectUnknownKeys(allowing: ["accent", "gradient"])
    let accent: String = try object.value("accent")
    let gradient: [String] = try object.value("gradient")
    guard !gradient.isEmpty else {
      throw DeckDecodingError.emptyGradient
    }

    try self.init(accent: ThemeColor(hex: accent), gradient: gradient.map(ThemeColor.init(hex:)))
  }
}
