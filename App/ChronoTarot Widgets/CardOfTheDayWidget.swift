import SwiftUI
import WidgetKit
import Widgets

/// The widget extension's entry point: the card-of-the-day widget, on the
/// watch face and in the Smart Stack (FR-SYS-4). Everything it does lives in
/// ChronoTarotKit's Widgets module; this target hands it the real clock,
/// calendar and journal, through `LiveTimelineProvider`, and names the
/// families it shows in, which exist on watchOS alone (docs/adr/0028). A
/// `WidgetBundle` comes with the extension's second widget.
@main
struct CardOfTheDayWidget: Widget {
  var body: some WidgetConfiguration {
    CardOfTheDayConfiguration.make(provider: LiveTimelineProvider())
      .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular])
  }
}
