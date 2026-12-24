import SwiftUI
import WidgetKit
import Widgets

// MARK: - ChronoTarotWidgets

/// The widget extension's entry point. Everything the widget does lives in
/// ChronoTarotKit's Widgets module; this target hands it the real clock and
/// calendar, through `LiveTimelineProvider`, and names the families it shows
/// in (docs/adr/0027).
@main
struct ChronoTarotWidgets: WidgetBundle {
  var body: some Widget {
    CardOfTheDayWidget()
  }
}

// MARK: - CardOfTheDayWidget
