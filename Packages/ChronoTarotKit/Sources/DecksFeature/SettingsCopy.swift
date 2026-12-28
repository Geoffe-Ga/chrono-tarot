import Foundation
import SwiftUI

/// Every line of text the Settings screen shows, by its key in DecksFeature's
/// own String Catalog, `Localizable.xcstrings` (NFR-7, docs/adr/0019).
///
/// The view reads its words only through this type, so a test can check
/// that each line is in the catalog and that the catalog holds nothing else.
enum SettingsCopy: String, CaseIterable {
  /// The heading over the toggles.
  case title = "settings.title"

  /// The toggle that lets draws come up reversed (FR-DRAW-3).
  case reversals = "settings.reversals"

  /// What VoiceOver adds to say what reversals do.
  case reversalsHint = "settings.reversals.hint"

  /// The toggle that shows a drawn card at once (UX-1).
  case quickReveal = "settings.quickReveal"

  /// What VoiceOver adds to say what quick reveal does.
  case quickRevealHint = "settings.quickReveal.hint"

  /// The heading over the decks (FR-DECK-1).
  case decksTitle = "decks.title"

  /// What a deck the wearer does not own says under its name (IAP-8).
  case deckNotOwned = "decks.notOwned"

  /// What VoiceOver adds to say what choosing an owned deck does.
  case deckHint = "decks.choose.hint"

  /// What VoiceOver adds to say what opening a deck that is not owned does.
  case deckPreviewHint = "decks.preview.hint"

  /// The Buy button's title: a format whose placeholder takes the price.
  case buy = "decks.buy"

  /// The Buy button's title while there is no price to name.
  case buyWithoutPrice = "decks.buy.noPrice"

  /// The Buy button's title while a purchase is under way.
  case buying = "decks.buying"

  /// What a deck's page says after a purchase that failed (IAP-6).
  case buyFailed = "decks.buy.failed"

  /// What it says after one that could not reach the App Store (IAP-6).
  case buyOffline = "decks.buy.offline"

  /// What it says after one whose signature does not hold.
  case buyUnverified = "decks.buy.unverified"

  /// What a deck's page says while its purchase waits for approval (IAP-6).
  case waitingForApproval = "decks.waiting"

  /// What a deck's page says until its price is known.
  case priceFinding = "decks.price.finding"

  /// What a deck's page says when its price cannot be had.
  case priceUnavailable = "decks.price.unavailable"

  /// What a deck's page says once the wearer owns it.
  case deckOwned = "decks.owned"

  /// The button that makes a deck just bought the active one.
  case useDeck = "decks.use"

  /// What a deck's page says while the deck is active.
  case deckInUse = "decks.inUse"

  /// The button that restores purchases (IAP-5).
  case restore = "decks.restore"

  /// The same button while they are being restored.
  case restoring = "decks.restoring"

  /// What shows above it once the wearer owns all they bought.
  case restoreDone = "decks.restore.done"

  /// What shows when the App Store has no purchase of theirs.
  case restoreNothing = "decks.restore.nothing"

  /// What shows when the App Store could not be reached.
  case restoreOffline = "decks.restore.offline"

  /// What shows after a restore that was cancelled, or failed otherwise.
  /// StoreKit may say "cancelled" of one that had no connection, so it is not
  /// passed over in silence.
  case restoreFailed = "decks.restore.failed"

  /// What shows when a purchase's signature does not hold.
  case restoreUnverified = "decks.restore.unverified"

  /// What shows when the decks cannot be read (ARCH-9).
  case decksFailed = "decks.failed"

  /// The row that opens About, and its heading (FR-SET-1).
  case aboutTitle = "about.title"

  /// The app's version: a format whose placeholder takes it.
  case aboutVersion = "about.version"

  /// What the app is for (docs/SPEC.md 6.6).
  case aboutPurpose = "about.purpose"

  /// That no draw remembers another (docs/adr/0003).
  case aboutShuffle = "about.shuffle"

  /// The heading over the privacy statement.
  case aboutPrivacyTitle = "about.privacy.title"

  /// The privacy statement (NFR-5, REL-4). It says only what the app does: it
  /// claims nothing about the watch's own backups.
  case aboutPrivacy = "about.privacy"

  /// The heading over the decks' attributions (REL-6).
  case aboutArtTitle = "about.art.title"

  /// What shows in their place when the decks cannot be read (ARCH-9).
  case aboutArtFailed = "about.art.failed"

  // MARK: Internal

  /// The bundle that holds DecksFeature's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line in the wearer's language.
  var string: String {
    Self.bundle.localizedString(forKey: rawValue, value: nil, table: nil)
  }

  /// The line as a view, looked up in DecksFeature's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }
}
