public import DeckLibrary

/// What About can say of whose art the decks carry (REL-6).
public enum DeckCredits: Hashable, Sendable {
  /// The decks are being read.
  case loading

  /// Every deck in the app, owned or not.
  case ready([DeckAttribution])

  /// The decks could not be read.
  case failed
}
