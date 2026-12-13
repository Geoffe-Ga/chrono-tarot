import Foundation
import SwiftUI
import TarotCore

/// Every line of text the Journal area shows or reads out, by its key in
/// JournalFeature's own String Catalog, `Localizable.xcstrings` (NFR-7,
/// docs/adr/0019).
///
/// The views read their words only through this type, so a test can check
/// that each line is in the catalog and that the catalog holds nothing else.
enum JournalCopy: String, CaseIterable {
  /// VoiceOver's label for entry detail's placeholder when the entry's deck,
  /// and so its art, cannot be found (FR-JRN-10, A11Y-1).
  case artUnavailable = "journal.detail.artUnavailable"

  /// The heading over the meaning in entry detail: the meaning as it was
  /// when the card was drawn (FR-JRN-3).
  case meaningHeading = "journal.detail.meaning"

  /// The heading over the note in entry detail (FR-JRN-3).
  case noteHeading = "journal.detail.note"

  /// Shown when the journal cannot be read (ARCH-9).
  case loadFailed = "journal.loadFailed"

  /// Shown at the end of the Journal when a page of older draws cannot be
  /// read (ARCH-9).
  case pageFailed = "journal.pageFailed"

  /// Shown when the journal holds no draws yet (FR-JRN-8).
  case empty = "journal.empty"

  /// VoiceOver's label for an entry: a format whose placeholders take the
  /// card's name, its orientation and the deck's name
  /// (`JournalRow.accessibilityLabel`, A11Y-1, owner ruling 3 on #29).
  case entryLabel = "journal.entry.label"

  /// The card was drawn the way up it is printed. Read by VoiceOver only.
  case upright = "journal.orientation.upright"

  /// The label under a reversed entry's name: the card was drawn upside
  /// down (A11Y-4, owner ruling 3 on #29).
  case reversed = "journal.orientation.reversed"

  // MARK: Internal

  /// The bundle that holds JournalFeature's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line in the wearer's language.
  var string: String {
    Self.bundle.localizedString(forKey: rawValue, value: nil, table: nil)
  }

  /// The line as a view, looked up in JournalFeature's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }

  /// The line that names `orientation`.
  static func orientation(_ orientation: Orientation) -> JournalCopy {
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
  }
}
