/// What the app refreshes the App Shortcuts' card names on: a change of
/// either part runs `CompositionRoot.refreshShortcuts(with:)` again (ARCH-8,
/// docs/adr/0031).
///
/// The first part runs it once Draw has read a deck. The second runs it when
/// the active deck changes, by the deck's identifier, because two decks may
/// share a name.
public struct ShortcutsRefresh: Hashable, Sendable {
  /// Whether Draw has read its deck, so the system may read it too.
  public let deckRead: Bool

  /// The active deck, as the Decks list last read it, or `nil` before that.
  public let activeDeckID: String?
}
