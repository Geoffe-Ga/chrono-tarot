import SwiftUI
import WidgetKit
import Widgets

/// The card-of-the-day widget, in the Smart Stack and the watch face's
/// rectangular slot (FR-SYS-4). The other accessory families come with the
/// card of the day itself, #54.
struct CardOfTheDayWidget: Widget {
  var body: some WidgetConfiguration {
    CardOfTheDayConfiguration.make(provider: LiveTimelineProvider())
      .supportedFamilies([.accessoryRectangular])
  }
}
