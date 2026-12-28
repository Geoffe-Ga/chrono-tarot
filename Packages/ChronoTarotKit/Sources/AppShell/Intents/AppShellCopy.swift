import Foundation

/// Every line AppShell says itself, in its intents and in the notice of a lost
/// deck, by its key in AppShell's own String
/// Catalog, `Localizable.xcstrings` (NFR-7, docs/adr/0019).
///
/// Each answer about a card is one whole line, with places for the card's
/// spoken name and its meaning, so a translator can order it as the language
/// needs. A test checks that each line is in the catalog, and that the
/// catalog holds nothing else.
enum AppShellCopy: String, CaseIterable {
  /// The "Draw a card" intent's name, as Shortcuts and Siri show it (FR-SYS-1).
  case drawCardTitle = "intent.drawCard.title"

  /// The answer for a card drawn upright and saved.
  case uprightSaved = "intent.drawCard.upright.saved"

  /// The answer for a card drawn reversed and saved.
  case reversedSaved = "intent.drawCard.reversed.saved"

  /// The answer for an upright card the journal did not save (FR-DRAW-4).
  case uprightNotSaved = "intent.drawCard.upright.notSaved"

  /// The answer for a reversed card the journal did not save.
  case reversedNotSaved = "intent.drawCard.reversed.notSaved"

  /// The answer for an upright card drawn while the journal cannot be
  /// opened (NFR-9).
  case uprightUnopenable = "intent.drawCard.upright.unopenable"

  /// The answer for a reversed card drawn while the journal cannot be opened.
  case reversedUnopenable = "intent.drawCard.reversed.unopenable"

  /// The answer when the deck cannot be loaded, so nothing was drawn
  /// (FR-DRAW-8).
  case deckFailed = "intent.drawCard.deckFailed"

  /// The "Look up a card" intent's name, as Shortcuts and Siri show it
  /// (FR-SYS-2).
  case lookUpCardTitle = "intent.lookUpCard.title"

  /// What Siri asks when the wearer names no card to look up.
  case whichCard = "intent.lookUpCard.whichCard"

  /// The answer for a card looked up: its name and its upright meaning.
  case lookedUp = "intent.lookUpCard.upright"

  /// The answer when the deck cannot be opened, so no card was looked up.
  case lookUpDeckFailed = "intent.lookUpCard.deckFailed"

  /// The answer when a saved card is not one this version knows.
  case noSuchCard = "intent.lookUpCard.noSuchCard"

  /// What Shortcuts calls a card, as a kind of value and as the name of the
  /// lookup's one parameter.
  case cardType = "intent.card.type"

  /// Why no cards can be listed or searched when the deck cannot be opened.
  case cardsDeckFailed = "intent.card.deckFailed"

  /// The title of the notice that the deck the wearer chose is gone (IAP-4).
  case lostDeckTitle = "lostDeck.title"

  /// What that notice says: the deck lost, the deck now in use, and how to
  /// get it back.
  case lostDeckMessage = "lostDeck.message"

  /// The button that closes that notice.
  case lostDeckDone = "lostDeck.done"

  // MARK: Internal

  /// The bundle that holds AppShell's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The same bundle, as a localized string resource names it.
  static var bundleDescription: LocalizedStringResource.BundleDescription {
    .atURL(bundle.bundleURL)
  }
}
