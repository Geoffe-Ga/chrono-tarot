import Foundation
import SwiftUI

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

  /// Card detail: the heading over the upright meaning.
  case upright = "reference.detail.upright"

  /// Card detail: the heading over the reversed meaning.
  case reversed = "reference.detail.reversed"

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
}
