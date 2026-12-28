public import Foundation
public import TarotCore

/// Why the deck library could not serve a deck (ARCH-9).
///
/// A pack that breaks the deck contract fails the whole load and is named:
/// bundled packs are checked before they are committed (`scripts/deck
/// validate`), so one that fails here is a defect to show, never a pack to
/// skip quietly (docs/SPEC.md 8.5).
public enum DeckLibraryError: Error, Hashable, Sendable {
  /// A directory of deck packs does not exist or cannot be listed.
  case sourceUnavailable(URL)

  /// A file a pack needs, such as its `deck.json` or the base text, cannot be read.
  case unreadable(URL)

  /// A pack's `deck.json` breaks the deck contract. It names the pack's directory.
  case malformed(deck: String, DeckDecodingError)

  /// The base text a pack inherits is not in the base-text format. It names
  /// the pack's directory.
  case malformedBaseText(deck: String, DeckDecodingError)

  /// A pack breaks a rule of docs/SPEC.md 8.5. It names the pack's directory.
  case invalid(deck: String, DeckValidationError)

  /// Two packs share this deck identifier.
  case duplicateDeck(String)

  /// No pack has this deck identifier.
  case deckNotFound(String)

  /// The wearer does not own the deck with this identifier, so it cannot be
  /// made active, and its art beyond the preview cards is not shown (IAP-8).
  case deckNotOwned(String)

  /// Whether the wearer owns the deck with this identifier is not known yet,
  /// since the check was cut short before it had ever been answered. Only a
  /// cancelled task is told so, and only of a premium deck: neither the
  /// wearer's choice nor what they own is guessed at (docs/adr/0037).
  case ownershipUnknown(String)

  /// No pack is free, so there is no deck to open on (IAP-12).
  case noFreeDeck
}
