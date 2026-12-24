import SwiftUI
import WidgetKit
import Widgets

/// The widget extension's entry point: the card-of-the-day widget, in the
/// Smart Stack and the watch face's rectangular slot (FR-SYS-4). Everything
/// it does lives in ChronoTarotKit's Widgets module; this target hands it the
/// real clock and calendar, through `LiveTimelineProvider`, and names the
/// families it shows in, which exist on watchOS alone (docs/adr/0027). The
/// other families come with the card of the day itself, #54, and a
/// `WidgetBundle` with the extension's second widget.
@main
struct CardOfTheDayWidget: Widget {
  var body: some WidgetConfiguration {
    CardOfTheDayConfiguration.make(provider: LiveTimelineProvider())
      .supportedFamilies([.accessoryRectangular])
  }
}
