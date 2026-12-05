import Foundation
import SwiftUI

/// Every line of text the Draw area shows or announces, by its key in
/// DrawFeature's own String Catalog, `Localizable.xcstrings` (NFR-7,
/// docs/adr/0019).
///
/// The view and its announcements read their words only through this type,
/// so a test can check that each line is in the catalog and that the
/// catalog holds nothing else.
enum DrawCopy: String, CaseIterable {
  /// Above the Draw button before the first card.
  case prompt = "draw.prompt"

  /// The Draw button's title.
  case drawButton = "draw.button"

  /// Beside a card that could not be saved (FR-DRAW-4).
  case notSaved = "draw.notSaved"

  /// What VoiceOver says when a card could not be saved.
  case notSavedAnnouncement = "draw.notSaved.announcement"

  /// The heading of the screen shown when the deck cannot be loaded (FR-DRAW-8).
  case deckFailedTitle = "draw.deckFailed.title"

  /// The explanation under that heading.
  case deckFailedMessage = "draw.deckFailed.message"

  /// The Retry button's title.
  case retryButton = "draw.retry"

  /// The Retry button's title while a Retry is running.
  case retryingButton = "draw.retrying"

  /// What VoiceOver adds to say what Retry does.
  case retryHint = "draw.retry.hint"

  /// What VoiceOver says when a Retry fails.
  case retryFailedAnnouncement = "draw.retryFailed.announcement"

  // MARK: Internal

  /// The bundle that holds DrawFeature's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line in the wearer's language.
  var string: String {
    Self.bundle.localizedString(forKey: rawValue, value: nil, table: nil)
  }

  /// The line as a view, looked up in DrawFeature's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }
}
