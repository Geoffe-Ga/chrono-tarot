import Foundation
import SwiftUI
import TarotCore

/// Every line of text the Reference area shows, by its key in
/// ReferenceFeature's own String Catalog, `Localizable.xcstrings` (NFR-7,
/// docs/adr/0019).
///
/// The views read their words only through this type, so a test can check
/// that each line is in the catalog and that the catalog holds nothing else.
enum ReferenceCopy: String, CaseIterable {
  /// The area's title, over its list of groups.
  case title = "reference.title"

  /// How many cards a group holds: a plural whose placeholder takes the count.
  case groupCount = "reference.group.count"

  /// Shown while the deck loads.
  case loading = "reference.loading"

  /// The heading shown when the deck cannot be loaded.
  case failedTitle = "reference.failed.title"

  /// The explanation under that heading.
  case failedMessage = "reference.failed.message"

  /// The Retry button's title.
  case retry = "reference.retry"

  /// What VoiceOver adds to say what Retry does.
  case retryHint = "reference.retry.hint"

  /// Card detail: the card lies upright. The label under the name, the Flip
  /// control's value, and the heading over the upright meaning.
  case upright = "reference.detail.upright"

  /// Card detail: the card lies reversed. The label under the name, the
  /// Flip control's value, and the heading over the reversed meaning.
  case reversed = "reference.detail.reversed"

  /// Card detail: the title of the control that flips the card.
  case flip = "reference.detail.flip"

  /// What VoiceOver adds to say what Flip does.
  case flipHint = "reference.detail.flip.hint"

  /// VoiceOver's label for the card's art in detail, a button that shows it
  /// at the full width of the screen.
  case enlargeArt = "reference.detail.enlargeArt"

  /// What VoiceOver reads for a card's heading: a format whose placeholders
  /// take the name, then the orientation.
  case cardLabel = "reference.detail.label"

  /// The search field's prompt, before anything is typed.
  case searchPrompt = "reference.search.prompt"

  /// Shown in place of results when a search finds no card.
  case noResults = "reference.search.empty"

  /// What VoiceOver reads for a search result: a format whose placeholders
  /// take the card's name, then its group's name.
  case searchResultLabel = "reference.search.result.label"

  /// The heading over the cards last viewed, at the top of the first page.
  case recentsHeader = "reference.recents.header"

  /// The heading over the decks the wearer does not own, below the groups.
  case lockedHeader = "reference.locked.header"

  /// How many preview cards such a deck shows: a plural whose placeholder
  /// takes the count.
  case previewCount = "reference.locked.count"

  // MARK: Internal

  /// The bundle that holds ReferenceFeature's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line in the wearer's language.
  var string: String {
    Self.bundle.localizedString(forKey: rawValue, value: nil, table: nil)
  }

  /// The line as a view, looked up in ReferenceFeature's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }

  /// The word for `orientation`: "Upright" or "Reversed".
  static func orientation(_ orientation: Orientation) -> ReferenceCopy {
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
  }
}
