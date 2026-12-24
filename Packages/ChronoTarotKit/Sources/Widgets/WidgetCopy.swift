import Foundation
import SwiftUI

/// Every line of text the widget shows, by its key in the Widgets module's
/// own String Catalog, `Localizable.xcstrings` (NFR-7, docs/adr/0019).
///
/// The widget reads its words only through this type, so a test can check
/// that each line is in the catalog and that the catalog holds nothing else.
enum WidgetCopy: String, CaseIterable {
  /// The heading on the watch face and in the Smart Stack.
  case title = "widget.cardOfTheDay.title"

  /// The line under the heading before today's card is drawn (FR-DAY-3).
  case invitation = "widget.cardOfTheDay.invitation"

  /// The widget's name where the wearer chooses widgets.
  case name = "widget.cardOfTheDay.name"

  /// The widget's description where the wearer chooses widgets.
  case summary = "widget.cardOfTheDay.summary"

  // MARK: Internal

  /// The bundle that holds the Widgets module's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The line as a view, looked up in the Widgets module's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }
}
