public import DesignSystem

/// The looks Draw knows of (DS-6, docs/adr/0040).
public extension DrawModel {
  /// The active deck's, which every area but Draw wears, or `nil` until the
  /// deck is first read. A deck that later fails to load leaves the last one.
  var interfaceLook: DeckLook? {
    theme.map(DeckLook.init)
  }
}

extension DrawModel {
  /// What Draw and its sheets wear: the active deck's, or while a card is on
  /// show the look of the deck it was drawn from (docs/adr/0030).
  var shownLook: DeckLook? {
    shownTheme.map(DeckLook.init)
  }
}
