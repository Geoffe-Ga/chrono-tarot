import Foundation
import SwiftUI
import TarotCore

/// Every line of text the widget shows, by its key in the Widgets module's
/// own String Catalog, `Localizable.xcstrings` (NFR-7, docs/adr/0019).
///
/// The widget reads its words only through this type, so a test can check
/// that each line is in the catalog and that the catalog holds nothing else.
enum WidgetCopy: String, CaseIterable {
  /// The heading on the watch face and in the Smart Stack.
  case title = "widget.cardOfTheDay.title"

  /// Before today's card is drawn (FR-DAY-3), in Draw's own words.
  case invitation = "widget.cardOfTheDay.invitation"

  /// The same invitation where only one short word fits.
  case draw = "widget.cardOfTheDay.draw"

  /// Under the heading while it is not known whether today has a card.
  case unknown = "widget.cardOfTheDay.unknown"

  /// Today's card on one line: a format whose placeholders take its name and
  /// its moon phase (FR-DAY-4).
  case stamped = "widget.cardOfTheDay.stamped"

  /// The same for a reversed card: its name, that it is reversed (A11Y-4),
  /// and its moon phase.
  case stampedReversed = "widget.cardOfTheDay.stamped.reversed"

  /// VoiceOver's label for today's card, as Draw reads it: a format whose
  /// placeholders take its name, orientation, deck and moon phase (A11Y-1).
  case cardLabel = "widget.cardOfTheDay.label"

  /// The card lies the way it is printed.
  case upright = "widget.orientation.upright"

  /// The card lies upside down.
  case reversed = "widget.orientation.reversed"

  /// The moon-phase stamp: new moon (FR-DAY-4).
  case newMoon = "widget.moonPhase.newMoon"

  /// The moon-phase stamp: waxing crescent (FR-DAY-4).
  case waxingCrescent = "widget.moonPhase.waxingCrescent"

  /// The moon-phase stamp: first quarter (FR-DAY-4).
  case firstQuarter = "widget.moonPhase.firstQuarter"

  /// The moon-phase stamp: waxing gibbous (FR-DAY-4).
  case waxingGibbous = "widget.moonPhase.waxingGibbous"

  /// The moon-phase stamp: full moon (FR-DAY-4).
  case fullMoon = "widget.moonPhase.fullMoon"

  /// The moon-phase stamp: waning gibbous (FR-DAY-4).
  case waningGibbous = "widget.moonPhase.waningGibbous"

  /// The moon-phase stamp: last quarter (FR-DAY-4).
  case lastQuarter = "widget.moonPhase.lastQuarter"

  /// The moon-phase stamp: waning crescent (FR-DAY-4).
  case waningCrescent = "widget.moonPhase.waningCrescent"

  /// The widget's name where the wearer chooses widgets.
  case name = "widget.cardOfTheDay.name"

  /// The widget's description where the wearer chooses widgets.
  case summary = "widget.cardOfTheDay.summary"

  /// The draw control's name, on the control and where the wearer chooses
  /// controls (FR-SYS-5).
  case drawControlName = "control.draw.name"

  /// The draw control's description where the wearer chooses controls.
  case drawControlSummary = "control.draw.summary"

  /// What the system calls the kind of thing the draw control opens.
  case drawControlTarget = "control.draw.target"

  /// What the system calls the one thing it opens: the Draw area.
  case drawControlTargetDraw = "control.draw.target.draw"

  // MARK: Internal

  /// The bundle that holds the Widgets module's String Catalog.
  static var bundle: Bundle {
    .module
  }

  /// The same bundle, as a localized string resource names it.
  static var bundleDescription: LocalizedStringResource.BundleDescription {
    .atURL(bundle.bundleURL)
  }

  /// The line as a view, looked up in the Widgets module's catalog.
  var text: Text {
    Text(LocalizedStringKey(rawValue), bundle: Self.bundle)
  }

  /// The line in the wearer's language.
  var string: String {
    Self.bundle.localizedString(forKey: rawValue, value: nil, table: nil)
  }

  /// The line that names `phase`.
  static func moonPhase(_ phase: MoonPhase) -> WidgetCopy {
    switch phase {
    case .newMoon: .newMoon
    case .waxingCrescent: .waxingCrescent
    case .firstQuarter: .firstQuarter
    case .waxingGibbous: .waxingGibbous
    case .fullMoon: .fullMoon
    case .waningGibbous: .waningGibbous
    case .lastQuarter: .lastQuarter
    case .waningCrescent: .waningCrescent
    }
  }

  /// The line that names `orientation`.
  static func orientation(_ orientation: Orientation) -> WidgetCopy {
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
  }
}
