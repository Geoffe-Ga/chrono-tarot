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

  /// What shows when the decks cannot be read (ARCH-9).
  case decksFailed = "decks.failed"

  // MARK: Internal

  /// The bundle that holds DecksFeature's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line as a view, looked up in DecksFeature's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }
}
