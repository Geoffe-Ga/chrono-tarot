/// The gear that opens Settings, as the Draw area shows it (SPEC 6.1).
///
/// The gear has a row of its own above the screen. While a draw runs the
/// row keeps its height with the gear hidden in it, so the orb under it
/// stays where it was until it morphs, rather than jumping up the height of
/// a tap target first (re: #133).
enum SettingsGear: Equatable {
  /// Offered: at the draw control and on the deck-failure screen.
  case shown

  /// Its row is kept while a draw runs, but the gear is invisible, answers
  /// no touch and is hidden from VoiceOver: the reveal that ends the draw
  /// would shut a sheet just opened.
  case reserved

  /// Neither the gear nor its row: over the card, shown at full height.
  case absent

  // MARK: Internal

  /// Whether the gear's row is laid out, taking its height above the screen.
  var holdsRow: Bool {
    self != .absent
  }

  /// Whether the gear can be seen, touched and found by VoiceOver.
  var isOffered: Bool {
    self == .shown
  }
}
