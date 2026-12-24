import Foundation

/// Every line AppShell's intents say, by its key in AppShell's own String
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
